package com.akomafitness;

import com.akomafitness.config.DbConfig;
import com.akomafitness.dao.BookingDao;
import com.akomafitness.dao.MemberDao;
import org.junit.jupiter.api.Test;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * Tests that run against the real akoma_fitness database (built with 01_schema.sql and 02_seed.sql).
 * Each test leaves the database as it found it.
 */
class AkomaTest {

    private final BookingDao bookingDao = new BookingDao();
    private final MemberDao memberDao = new MemberDao();

    @Test
    void ninthBookingInAFullClassIsRefused() {
        // Session 6 (Strength, 2025-02-07) has capacity 8 and seats 1-8 are taken.
        assertThrows(SQLException.class, () -> bookingDao.create(4, 6, 9, 1));
    }

    @Test
    void aSeatThatIsAlreadyTakenIsRefused() {
        // Seat 3 in session 6 already belongs to someone.
        assertThrows(SQLException.class, () -> bookingDao.create(10, 6, 3, 1));
    }

    @Test
    void anEmailInCapitalLettersIsRefused() {
        assertThrows(SQLException.class, () -> memberDao.create("Test Upper", "TEST.UPPER@example.com", "0240000000"));
    }

    @Test
    void ifTheAuditRowFailsTheBookingIsUndoneToo() throws SQLException {
        int bookingsBefore = bookingDao.findBySession(20).size();

        // Staff 999 does not exist, so writing the audit row fails...
        assertThrows(SQLException.class, () -> bookingDao.create(1, 20, 8, 999));

        // ...and because both happen in one transaction, the booking was rolled back as well.
        assertEquals(bookingsBefore, bookingDao.findBySession(20).size());
    }

    @Test
    void createAndCancelEachWriteOneAuditRow() throws SQLException {
        // Session 20 (Strength, 2025-02-27) has seats 1-5 taken, so seat 8 is free.
        int bookingId = bookingDao.create(1, 20, 8, 1);
        bookingDao.cancel(bookingId, 1);

        assertEquals("CANCELLED", bookingDao.findById(bookingId).getStatus());
        assertEquals(2, countAuditRows(bookingId));   // one INSERT row + one CANCEL row

        removeTestBooking(bookingId);
    }

    // ---------------------------------------------------------------- helpers

    private int countAuditRows(int bookingId) throws SQLException {
        String sql = "SELECT COUNT(*) FROM audit_log WHERE table_name = 'booking' AND record_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, bookingId);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getInt(1);
            }
        }
    }

    /** Removes the booking (and its audit rows) that this test created, so the seed data stays the same. */
    private void removeTestBooking(int bookingId) throws SQLException {
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement deleteAudit = conn.prepareStatement(
                     "DELETE FROM audit_log WHERE table_name = 'booking' AND record_id = ?");
             PreparedStatement deleteBooking = conn.prepareStatement(
                     "DELETE FROM booking WHERE booking_id = ?")) {
            deleteAudit.setInt(1, bookingId);
            deleteAudit.executeUpdate();
            deleteBooking.setInt(1, bookingId);
            deleteBooking.executeUpdate();
        }
    }
}
