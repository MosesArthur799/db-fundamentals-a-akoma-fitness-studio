package com.akomafitness.dao;

import com.akomafitness.config.DbConfig;
import com.akomafitness.model.Booking;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

/**
 * Create, read, update and cancel for the booking table.
 *
 * Every change to a booking also writes one row to audit_log, in the SAME transaction:
 *   conn.setAutoCommit(false)  -> start the transaction
 *   ... change the booking, then write the audit row ...
 *   conn.commit()              -> save both together
 *   conn.rollback()            -> if anything fails, undo both
 * So a booking change can never be saved without its audit row, or the other way round.
 *
 * There is no delete: a booking is cancelled instead, so its history is never lost.
 */
public class BookingDao {

    /** CREATE: books a seat for a member in a session. Returns the new booking_id. */
    public int create(int memberId, int sessionId, int seatNo, int staffId) throws SQLException {
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
            try {
                // 1. Look up the session's capacity (the booking stores a copy of it).
                int capacity = getSessionCapacity(conn, sessionId);

                // 2. Insert the booking. PostgreSQL refuses it if the seat is outside 1..capacity
                //    or already taken, so overbooking is impossible.
                String sql = "INSERT INTO booking (member_id, session_id, capacity, seat_no) VALUES (?, ?, ?, ?)";
                int bookingId;
                try (PreparedStatement ps = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
                    ps.setInt(1, memberId);
                    ps.setInt(2, sessionId);
                    ps.setInt(3, capacity);
                    ps.setInt(4, seatNo);
                    ps.executeUpdate();
                    try (ResultSet keys = ps.getGeneratedKeys()) {
                        keys.next();
                        bookingId = keys.getInt(1);
                    }
                }

                // 3. Write the audit row (there is no "before", so old_data is null).
                writeAudit(conn, staffId, bookingId, "INSERT", null);

                conn.commit();
                return bookingId;
            } catch (SQLException e) {
                conn.rollback();
                throw e;
            }
        }
    }

    /** READ one: returns the booking, or null if there is no booking with that id. */
    public Booking findById(int bookingId) throws SQLException {
        String sql = "SELECT booking_id, member_id, session_id, capacity, seat_no, status FROM booking WHERE booking_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, bookingId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return toBooking(rs);
                }
                return null;
            }
        }
    }

    /** READ many: returns all bookings for one session (cancelled ones too). */
    public List<Booking> findBySession(int sessionId) throws SQLException {
        String sql = "SELECT booking_id, member_id, session_id, capacity, seat_no, status FROM booking "
                + "WHERE session_id = ? ORDER BY booking_id";
        List<Booking> bookings = new ArrayList<>();
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, sessionId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    bookings.add(toBooking(rs));
                }
            }
        }
        return bookings;
    }

    /** UPDATE: moves a booking to another seat. Returns true if the booking was found. */
    public boolean changeSeat(int bookingId, int newSeatNo, int staffId) throws SQLException {
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
            try {
                // 1. Remember how the booking looked before the change.
                String oldData = getBookingAsJson(conn, bookingId);
                if (oldData == null) {
                    conn.rollback();
                    return false;
                }

                // 2. Change the seat.
                String sql = "UPDATE booking SET seat_no = ? WHERE booking_id = ?";
                try (PreparedStatement ps = conn.prepareStatement(sql)) {
                    ps.setInt(1, newSeatNo);
                    ps.setInt(2, bookingId);
                    ps.executeUpdate();
                }

                // 3. Write the audit row with the old and new values.
                writeAudit(conn, staffId, bookingId, "UPDATE", oldData);

                conn.commit();
                return true;
            } catch (SQLException e) {
                conn.rollback();
                throw e;
            }
        }
    }

    /** CANCEL (instead of delete): marks the booking cancelled and frees its seat. */
    public boolean cancel(int bookingId, int staffId) throws SQLException {
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
            try {
                // 1. Remember how the booking looked before the change.
                String oldData = getBookingAsJson(conn, bookingId);
                if (oldData == null) {
                    conn.rollback();
                    return false;
                }

                // 2. Cancel it. seat_no becomes NULL so someone else can take the seat.
                String sql = "UPDATE booking SET status = 'CANCELLED', seat_no = NULL WHERE booking_id = ?";
                try (PreparedStatement ps = conn.prepareStatement(sql)) {
                    ps.setInt(1, bookingId);
                    ps.executeUpdate();
                }

                // 3. Write the audit row with the old and new values.
                writeAudit(conn, staffId, bookingId, "CANCEL", oldData);

                conn.commit();
                return true;
            } catch (SQLException e) {
                conn.rollback();
                throw e;
            }
        }
    }

    // ---------------------------------------------------------------- helpers

    /** Returns the capacity of a session. */
    private int getSessionCapacity(Connection conn, int sessionId) throws SQLException {
        String sql = "SELECT capacity FROM class_session WHERE session_id = ?";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, sessionId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    throw new SQLException("Session " + sessionId + " does not exist");
                }
                return rs.getInt("capacity");
            }
        }
    }

    /**
     * Returns the whole booking row as JSON text, or null if not found.
     * to_jsonb(b) is a PostgreSQL function that turns a row into JSON, for example:
     * {"booking_id": 99, "seat_no": 6, "status": "CONFIRMED", ...}
     */
    private String getBookingAsJson(Connection conn, int bookingId) throws SQLException {
        String sql = "SELECT to_jsonb(b)::text FROM booking b WHERE b.booking_id = ?";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, bookingId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return rs.getString(1);
                }
                return null;
            }
        }
    }

    /**
     * Writes one audit_log row: who made the change (staffId), which booking, what action,
     * the booking before the change (oldData) and the booking after the change (newData).
     */
    private void writeAudit(Connection conn, int staffId, int bookingId, String action, String oldData)
            throws SQLException {
        // Read the booking as it looks now, after the change.
        String newData = getBookingAsJson(conn, bookingId);

        String sql = "INSERT INTO audit_log (staff_id, table_name, record_id, action, old_data, new_data) "
                + "VALUES (?, 'booking', ?, ?, CAST(? AS jsonb), CAST(? AS jsonb))";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, staffId);
            ps.setInt(2, bookingId);
            ps.setString(3, action);
            ps.setString(4, oldData);
            ps.setString(5, newData);
            ps.executeUpdate();
        }
    }

    /** Turns the current row of a ResultSet into a Booking object. */
    private Booking toBooking(ResultSet rs) throws SQLException {
        // getObject is used for seat_no because it can be NULL (cancelled booking).
        Integer seatNo = (Integer) rs.getObject("seat_no");
        return new Booking(
                rs.getInt("booking_id"),
                rs.getInt("member_id"),
                rs.getInt("session_id"),
                rs.getInt("capacity"),
                seatNo,
                rs.getString("status"));
    }
}
