package com.akomafitness.dao;

import com.akomafitness.config.DbConfig;
import com.akomafitness.model.Booking;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class BookingDaoTest {

    private final BookingDao bookingDao = new BookingDao();
    private final List<Integer> createdBookingIds = new ArrayList<>();

    @AfterEach
    void cleanupTestRows() throws SQLException {
        if (createdBookingIds.isEmpty()) {
            return;
        }
        try (Connection conn = DbConfig.getConnection()) {
            conn.setAutoCommit(false);
            try (PreparedStatement psAudit = conn.prepareStatement(
                    "DELETE FROM audit_log WHERE table_name = 'booking' AND record_id = ?");
                 PreparedStatement psBooking = conn.prepareStatement(
                         "DELETE FROM booking WHERE booking_id = ?")) {
                for (Integer bookingId : createdBookingIds) {
                    psAudit.setInt(1, bookingId);
                    psAudit.executeUpdate();
                    psBooking.setInt(1, bookingId);
                    psBooking.executeUpdate();
                }
                conn.commit();
            } catch (SQLException ex) {
                conn.rollback();
                throw ex;
            }
        } finally {
            createdBookingIds.clear();
        }
    }

    @Test
    void overbookingPastCapacityIsRejected() {
        int initialCount = bookingDao.findBySessionId(6).size();

        DataAccessException ex = assertThrows(
                DataAccessException.class,
                () -> bookingDao.create(new Booking(4, 6, 8, 9, "CONFIRMED"), 1)
        );

        SQLException sqlEx = assertInstanceOf(SQLException.class, ex.getCause());
        assertEquals("23514", sqlEx.getSQLState());
        assertEquals(initialCount, bookingDao.findBySessionId(6).size());
    }

    @Test
    void duplicateSeatInSameSessionIsRejected() {
        DataAccessException ex = assertThrows(
                DataAccessException.class,
                () -> bookingDao.create(new Booking(10, 6, 8, 3, "CONFIRMED"), 1)
        );

        SQLException sqlEx = assertInstanceOf(SQLException.class, ex.getCause());
        assertEquals("23505", sqlEx.getSQLState());
    }

    @Test
    void mismatchedCapacityIsRejectedByCompositeForeignKey() {
        DataAccessException ex = assertThrows(
                DataAccessException.class,
                () -> bookingDao.create(new Booking(4, 6, 9, 9, "CONFIRMED"), 1)
        );

        SQLException sqlEx = assertInstanceOf(SQLException.class, ex.getCause());
        assertEquals("23503", sqlEx.getSQLState());
    }

    @Test
    void duplicateActiveMemberInSameSessionIsRejected() {
        DataAccessException ex = assertThrows(
                DataAccessException.class,
                () -> bookingDao.create(new Booking(2, 3, 8, 6, "CONFIRMED"), 1)
        );

        SQLException sqlEx = assertInstanceOf(SQLException.class, ex.getCause());
        assertEquals("23505", sqlEx.getSQLState());
    }

    @Test
    void auditFailureRollsBackBookingInsertAtomically() {
        int beforeCount = bookingDao.findBySessionId(20).size();

        DataAccessException ex = assertThrows(
                DataAccessException.class,
                () -> bookingDao.create(new Booking(1, 20, 8, 6, "CONFIRMED"), 999_999)
        );

        SQLException sqlEx = assertInstanceOf(SQLException.class, ex.getCause());
        assertEquals("23503", sqlEx.getSQLState());
        assertEquals(beforeCount, bookingDao.findBySessionId(20).size());
    }

    @Test
    void createUpdateAndCancelWriteAuditLogAtomically() throws SQLException {
        Booking created = bookingDao.create(new Booking(1, 20, 8, 6, "CONFIRMED"), 1);
        createdBookingIds.add(created.getBookingId());

        assertEquals("CONFIRMED", created.getStatus());
        assertEquals(6, created.getSeatNo());
        assertTrue(bookingDao.updateSeat(created.getBookingId(), 7, 1));
        assertTrue(bookingDao.cancel(created.getBookingId(), 1));

        Booking cancelled = bookingDao.findById(created.getBookingId()).orElseThrow();
        assertEquals("CANCELLED", cancelled.getStatus());
        assertNull(cancelled.getSeatNo());

        List<String> actions = new ArrayList<>();
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(
                     "SELECT action FROM audit_log WHERE table_name = 'booking' AND record_id = ? ORDER BY audit_id")) {
            ps.setInt(1, created.getBookingId());
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    actions.add(rs.getString("action"));
                }
            }
        }
        assertEquals(List.of("INSERT", "UPDATE", "CANCEL"), actions);
    }
}
