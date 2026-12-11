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
        String selectCapacitySql = "SELECT capacity FROM class_session WHERE session_id = ?";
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
                        'seat_no', ?,
                        'status', ?
                    )
                )
                """;
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
            try {
                int sessionCapacity;
                try (PreparedStatement psCap = conn.prepareStatement(selectCapacitySql)) {
                    psCap.setInt(1, booking.getSessionId());
                    try (ResultSet rsCap = psCap.executeQuery()) {
                        if (!rsCap.next()) {
                            throw new DataAccessException("Session not found: " + booking.getSessionId());
                        }
                        sessionCapacity = rsCap.getInt("capacity");
                    }
                }

                String status = booking.getStatus() == null ? "CONFIRMED" : booking.getStatus();
                Booking created;
                try (PreparedStatement psBooking = conn.prepareStatement(insertBookingSql)) {
                    psBooking.setInt(1, booking.getMemberId());
                    psBooking.setInt(2, booking.getSessionId());
                    psBooking.setInt(3, sessionCapacity);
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
            } catch (Exception ex) {
                conn.rollback();
                if (ex instanceof SQLException sqlEx) {
                    throw new DataAccessException("Transaction rolled back while creating booking: " + sqlEx.getMessage(), sqlEx);
                }
                throw ex;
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
        String selectSql = """
                SELECT booking_id, member_id, session_id, capacity, seat_no, status, booked_at
                FROM booking
                WHERE booking_id = ?
                FOR UPDATE
                """;
        String updateSql = "UPDATE booking SET seat_no = ? WHERE booking_id = ?";
        String auditSql = """
                INSERT INTO audit_log (staff_id, table_name, record_id, action, old_data, new_data)
                VALUES (
                    ?,
                    'booking',
                    ?,
                    'UPDATE',
                    jsonb_build_object('seat_no', ?, 'status', ?),
                    jsonb_build_object('seat_no', ?, 'status', ?)
                )
                """;
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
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

                try (PreparedStatement psUpdate = conn.prepareStatement(updateSql)) {
                    psUpdate.setInt(1, newSeatNo);
                    psUpdate.setInt(2, bookingId);
                    if (psUpdate.executeUpdate() != 1) {
                        conn.rollback();
                        return false;
                    }
                }

                try (PreparedStatement psAudit = conn.prepareStatement(auditSql)) {
                    psAudit.setObject(1, staffId, Types.INTEGER);
                    psAudit.setInt(2, bookingId);
                    psAudit.setObject(3, existing.getSeatNo(), Types.INTEGER);
                    psAudit.setString(4, existing.getStatus());
                    psAudit.setInt(5, newSeatNo);
                    psAudit.setString(6, existing.getStatus());
                    psAudit.executeUpdate();
                }

                conn.commit();
                return true;
            } catch (Exception ex) {
                conn.rollback();
                if (ex instanceof SQLException sqlEx) {
                    throw new DataAccessException("Transaction rolled back while updating booking seat: " + sqlEx.getMessage(), sqlEx);
                }
                throw ex;
            }
        } catch (SQLException e) {
            throw new DataAccessException("Database connection error during updateSeat", e);
        }
    }

    public boolean cancel(int bookingId, Integer staffId) {
        String selectSql = """
                SELECT booking_id, member_id, session_id, capacity, seat_no, status, booked_at
                FROM booking
                WHERE booking_id = ?
                FOR UPDATE
                """;
        String cancelSql = "UPDATE booking SET status = 'CANCELLED', seat_no = NULL WHERE booking_id = ?";
        String auditSql = """
                INSERT INTO audit_log (staff_id, table_name, record_id, action, old_data, new_data)
                VALUES (
                    ?,
                    'booking',
                    ?,
                    'CANCEL',
                    jsonb_build_object('seat_no', ?, 'status', ?),
                    jsonb_build_object('seat_no', NULL::int, 'status', 'CANCELLED')
                )
                """;
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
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

                try (PreparedStatement psCancel = conn.prepareStatement(cancelSql)) {
                    psCancel.setInt(1, bookingId);
                    if (psCancel.executeUpdate() != 1) {
                        conn.rollback();
                        return false;
                    }
                }

                try (PreparedStatement psAudit = conn.prepareStatement(auditSql)) {
                    psAudit.setObject(1, staffId, Types.INTEGER);
                    psAudit.setInt(2, bookingId);
                    psAudit.setObject(3, existing.getSeatNo(), Types.INTEGER);
                    psAudit.setString(4, existing.getStatus());
                    psAudit.executeUpdate();
                }

                conn.commit();
                return true;
            } catch (Exception ex) {
                conn.rollback();
                if (ex instanceof SQLException sqlEx) {
                    throw new DataAccessException("Transaction rolled back while cancelling booking: " + sqlEx.getMessage(), sqlEx);
                }
                throw ex;
            }
        } catch (SQLException e) {
            throw new DataAccessException("Database connection error during cancel", e);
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
