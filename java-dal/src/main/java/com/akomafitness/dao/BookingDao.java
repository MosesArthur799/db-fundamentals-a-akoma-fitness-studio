package com.akomafitness.dao;

import com.akomafitness.config.DbConfig;
import com.akomafitness.model.Booking;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Types;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

public class BookingDao {

    public Booking create(Booking booking, Integer staffId) {
        String insertBookingSql = """
                INSERT INTO booking (member_id, session_id, capacity, seat_no, status)
                VALUES (?, ?, ?, ?, ?)
                RETURNING booking_id, member_id, session_id, capacity, seat_no, status, booked_at
                """;
        String insertAuditSql = """
                INSERT INTO audit_log (staff_id, table_name, record_id, action, old_data, new_data)
                VALUES (
                    ?,
                    'booking',
                    ?,
                    'INSERT',
                    NULL,
                    jsonb_build_object(
                        'booking_id', ?,
                        'member_id', ?,
                        'session_id', ?,
                        'capacity', ?,
                        'seat_no', CAST(? AS INT),
                        'status', CAST(? AS TEXT)
                    )
                )
                """;
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
            try {
                try {
                    String status = booking.getStatus() == null ? "CONFIRMED" : booking.getStatus();
                    Booking created;
                    try (PreparedStatement psBooking = conn.prepareStatement(insertBookingSql)) {
                        psBooking.setInt(1, booking.getMemberId());
                        psBooking.setInt(2, booking.getSessionId());
                        psBooking.setInt(3, booking.getCapacity());
                        psBooking.setObject(4, booking.getSeatNo(), Types.INTEGER);
                        psBooking.setString(5, status);
                        try (ResultSet rs = psBooking.executeQuery()) {
                            if (!rs.next()) {
                                throw new IllegalStateException("Insert into booking returned no row");
                            }
                            created = mapRow(rs);
                        }
                    }

                    try (PreparedStatement psAudit = conn.prepareStatement(insertAuditSql)) {
                        psAudit.setObject(1, staffId, Types.INTEGER);
                        psAudit.setInt(2, created.getBookingId());
                        psAudit.setInt(3, created.getBookingId());
                        psAudit.setInt(4, created.getMemberId());
                        psAudit.setInt(5, created.getSessionId());
                        psAudit.setInt(6, created.getCapacity());
                        psAudit.setObject(7, created.getSeatNo(), Types.INTEGER);
                        psAudit.setString(8, created.getStatus());
                        psAudit.executeUpdate();
                    }

                    conn.commit();
                    return created;
                } catch (SQLException ex) {
                    conn.rollback();
                    throw new DataAccessException(
                            "Failed to create booking for session " + booking.getSessionId()
                                    + " (SQLState=" + ex.getSQLState() + ")",
                            ex
                    );
                }
            } finally {
                conn.setAutoCommit(true);
            }
        } catch (SQLException e) {
            throw new DataAccessException("Database connection error during create", e);
        }
    }

    public Optional<Booking> findById(int bookingId) {
        String sql = """
                SELECT booking_id, member_id, session_id, capacity, seat_no, status, booked_at
                FROM booking
                WHERE booking_id = ?
                """;
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, bookingId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? Optional.of(mapRow(rs)) : Optional.empty();
            }
        } catch (SQLException e) {
            throw new DataAccessException("Failed to find booking id: " + bookingId, e);
        }
    }

    public List<Booking> findBySessionId(int sessionId) {
        String sql = """
                SELECT booking_id, member_id, session_id, capacity, seat_no, status, booked_at
                FROM booking
                WHERE session_id = ?
                ORDER BY seat_no NULLS LAST, booking_id
                """;
        List<Booking> bookings = new ArrayList<>();
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, sessionId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    bookings.add(mapRow(rs));
                }
                return bookings;
            }
        } catch (SQLException e) {
            throw new DataAccessException("Failed to find bookings for session id: " + sessionId, e);
        }
    }

    public boolean updateSeat(int bookingId, int newSeatNo, Integer staffId) {
        return updateBookingWithAudit(bookingId, newSeatNo, null, "UPDATE", staffId);
    }

    public boolean cancel(int bookingId, Integer staffId) {
        return updateBookingWithAudit(bookingId, null, "CANCELLED", "CANCEL", staffId);
    }

    private boolean updateBookingWithAudit(
            int bookingId,
            Integer newSeatNo,
            String newStatusOverride,
            String auditAction,
            Integer staffId
    ) {
        String selectSql = """
                SELECT booking_id, member_id, session_id, capacity, seat_no, status, booked_at
                FROM booking
                WHERE booking_id = ?
                FOR UPDATE
                """;
        String updateSql = "UPDATE booking SET seat_no = ?, status = ? WHERE booking_id = ? RETURNING seat_no, status";
        String auditSql = """
                INSERT INTO audit_log (staff_id, table_name, record_id, action, old_data, new_data)
                VALUES (
                    ?,
                    'booking',
                    ?,
                    ?,
                    jsonb_build_object('seat_no', CAST(? AS INT), 'status', CAST(? AS TEXT)),
                    jsonb_build_object('seat_no', CAST(? AS INT), 'status', CAST(? AS TEXT))
                )
                """;
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
            try {
                try {
                    Booking existing;
                    try (PreparedStatement psSelect = conn.prepareStatement(selectSql)) {
                        psSelect.setInt(1, bookingId);
                        try (ResultSet rs = psSelect.executeQuery()) {
                            if (!rs.next()) {
                                conn.rollback();
                                return false;
                            }
                            existing = mapRow(rs);
                        }
                    }

                    String targetStatus = newStatusOverride != null ? newStatusOverride : existing.getStatus();
                    Integer storedSeatNo;
                    String storedStatus;
                    try (PreparedStatement psUpdate = conn.prepareStatement(updateSql)) {
                        psUpdate.setObject(1, newSeatNo, Types.INTEGER);
                        psUpdate.setString(2, targetStatus);
                        psUpdate.setInt(3, bookingId);
                        try (ResultSet rs = psUpdate.executeQuery()) {
                            if (!rs.next()) {
                                conn.rollback();
                                return false;
                            }
                            storedSeatNo = rs.getObject("seat_no", Integer.class);
                            storedStatus = rs.getString("status");
                        }
                    }

                    try (PreparedStatement psAudit = conn.prepareStatement(auditSql)) {
                        psAudit.setObject(1, staffId, Types.INTEGER);
                        psAudit.setInt(2, bookingId);
                        psAudit.setString(3, auditAction);
                        psAudit.setObject(4, existing.getSeatNo(), Types.INTEGER);
                        psAudit.setString(5, existing.getStatus());
                        psAudit.setObject(6, storedSeatNo, Types.INTEGER);
                        psAudit.setString(7, storedStatus);
                        psAudit.executeUpdate();
                    }

                    conn.commit();
                    return true;
                } catch (SQLException ex) {
                    conn.rollback();
                    throw new DataAccessException(
                            "Failed to " + auditAction.toLowerCase() + " booking id: " + bookingId
                                    + " (SQLState=" + ex.getSQLState() + ")",
                            ex
                    );
                }
            } finally {
                conn.setAutoCommit(true);
            }
        } catch (SQLException e) {
            throw new DataAccessException("Database connection error during booking " + auditAction, e);
        }
    }

    private Booking mapRow(ResultSet rs) throws SQLException {
        return new Booking(
                rs.getInt("booking_id"),
                rs.getInt("member_id"),
                rs.getInt("session_id"),
                rs.getInt("capacity"),
                rs.getObject("seat_no", Integer.class),
                rs.getString("status"),
                rs.getObject("booked_at", OffsetDateTime.class)
        );
    }
}
