package com.akomafitness.dao;

import com.akomafitness.config.DbConfig;
import com.akomafitness.model.Booking;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

public class BookingDao {

    public Booking create(Booking booking) {
        String sql = """
                INSERT INTO booking (member_id, session_id, seat_no, status, booked_by)
                VALUES (?, ?, ?, ?, ?)
                RETURNING booking_id, member_id, session_id, seat_no, status, booked_by, booked_at
                """;
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, booking.getMemberId());
            ps.setInt(2, booking.getSessionId());
            ps.setInt(3, booking.getSeatNo());
            ps.setString(4, booking.getStatus());
            ps.setInt(5, booking.getBookedBy());
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return mapRow(rs);
                }
                throw new IllegalStateException("Insert into booking returned no row");
            }
        } catch (SQLException e) {
            throw new DataAccessException("Failed to create booking: " + e.getMessage(), e);
        }
    }

    public Booking createWithAudit(Booking booking, int staffId, String auditDetails) {
        String insertBookingSql = """
                INSERT INTO booking (member_id, session_id, seat_no, status, booked_by)
                VALUES (?, ?, ?, ?, ?)
                RETURNING booking_id, member_id, session_id, seat_no, status, booked_by, booked_at
                """;
        String insertAuditSql = """
                INSERT INTO audit_log (booking_id, action, changed_by, details)
                VALUES (?, 'INSERT', ?, ?)
                """;
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
            try {
                Booking created;
                try (PreparedStatement psBooking = conn.prepareStatement(insertBookingSql)) {
                    psBooking.setInt(1, booking.getMemberId());
                    psBooking.setInt(2, booking.getSessionId());
                    psBooking.setInt(3, booking.getSeatNo());
                    psBooking.setString(4, booking.getStatus());
                    psBooking.setInt(5, booking.getBookedBy());
                    try (ResultSet rs = psBooking.executeQuery()) {
                        if (!rs.next()) {
                            throw new IllegalStateException("Insert into booking returned no row");
                        }
                        created = mapRow(rs);
                    }
                }

                try (PreparedStatement psAudit = conn.prepareStatement(insertAuditSql)) {
                    psAudit.setInt(1, created.getBookingId());
                    psAudit.setInt(2, staffId);
                    psAudit.setString(3, auditDetails);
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
            throw new DataAccessException("Database connection error during createWithAudit", e);
        }
    }

    public Optional<Booking> findById(int bookingId) {
        String sql = """
                SELECT booking_id, member_id, session_id, seat_no, status, booked_by, booked_at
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
                SELECT booking_id, member_id, session_id, seat_no, status, booked_by, booked_at
                FROM booking
                WHERE session_id = ?
                ORDER BY seat_no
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

    public boolean updateStatusWithAudit(int bookingId, String newStatus, int staffId, String auditDetails) {
        String updateSql = "UPDATE booking SET status = ? WHERE booking_id = ?";
        String auditAction = "CANCELLED".equalsIgnoreCase(newStatus) ? "CANCEL" : "UPDATE";
        String auditSql = """
                INSERT INTO audit_log (booking_id, action, changed_by, details)
                VALUES (?, ?, ?, ?)
                """;
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
            try {
                int updatedRows;
                try (PreparedStatement psUpdate = conn.prepareStatement(updateSql)) {
                    psUpdate.setString(1, newStatus);
                    psUpdate.setInt(2, bookingId);
                    updatedRows = psUpdate.executeUpdate();
                }
                if (updatedRows != 1) {
                    conn.rollback();
                    return false;
                }

                try (PreparedStatement psAudit = conn.prepareStatement(auditSql)) {
                    psAudit.setInt(1, bookingId);
                    psAudit.setString(2, auditAction);
                    psAudit.setInt(3, staffId);
                    psAudit.setString(4, auditDetails);
                    psAudit.executeUpdate();
                }

                conn.commit();
                return true;
            } catch (Exception ex) {
                conn.rollback();
                if (ex instanceof SQLException sqlEx) {
                    throw new DataAccessException("Transaction rolled back while updating booking: " + sqlEx.getMessage(), sqlEx);
                }
                throw ex;
            }
        } catch (SQLException e) {
            throw new DataAccessException("Database connection error during updateStatusWithAudit", e);
        }
    }

    public boolean deleteById(int bookingId) {
        String sql = "DELETE FROM booking WHERE booking_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, bookingId);
            return ps.executeUpdate() == 1;
        } catch (SQLException e) {
            throw new DataAccessException("Failed to delete booking id: " + bookingId, e);
        }
    }

    private Booking mapRow(ResultSet rs) throws SQLException {
        return new Booking(
                rs.getInt("booking_id"),
                rs.getInt("member_id"),
                rs.getInt("session_id"),
                rs.getInt("seat_no"),
                rs.getString("status"),
                rs.getInt("booked_by"),
                rs.getObject("booked_at", OffsetDateTime.class)
        );
    }
}