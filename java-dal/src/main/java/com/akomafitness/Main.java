package com.akomafitness;

import com.akomafitness.dao.BookingDao;
import com.akomafitness.dao.DataAccessException;
import com.akomafitness.dao.MemberDao;
import com.akomafitness.model.Booking;
import com.akomafitness.model.Member;

import java.util.List;
import java.util.logging.Logger;

public class Main {
    static {
        System.setProperty("java.util.logging.SimpleFormatter.format", "[%4$s] %5$s%n");
    }

    private static final Logger LOGGER = Logger.getLogger(Main.class.getName());

    public static void main(String[] args) {
        MemberDao memberDao = new MemberDao();
        BookingDao bookingDao = new BookingDao();

        LOGGER.info("=== 1. MEMBER CRUD DEMO ===");
        List<Member> existingMembers = memberDao.findAll();
        LOGGER.info("Initial seeded member count: " + existingMembers.size());

        // Create
        Member createdMember = memberDao.create(
                new Member("Kwabena Boateng", "kwabena.test@example.com", "0244009988")
        );
        LOGGER.info("Created: " + createdMember);

        // Read
        Member fetchedMember = memberDao.findById(createdMember.getMemberId()).orElseThrow();
        LOGGER.info("Read by ID: " + fetchedMember);

        // Update
        boolean updated = memberDao.updatePhone(createdMember.getMemberId(), "0551112233");
        LOGGER.info("Updated phone: " + updated + " -> " +
                memberDao.findById(createdMember.getMemberId()).orElseThrow());

        // Delete
        boolean deletedMember = memberDao.deleteById(createdMember.getMemberId());
        LOGGER.info("Deleted temporary member: " + deletedMember);

        LOGGER.info("=== 2. BOOKING CRUD & ATOMIC AUDIT LOG DEMO ===");
        // Session 20 (2025-02-27 07:00 Strength, capacity 8) has 5 confirmed bookings (seats 1..5); seats 6..8 are free.
        // Staff ID 1 is Esi (FRONT_DESK). Member ID 1 is Ama Darko.
        Booking createdBooking = bookingDao.create(
                new Booking(1, 20, 8, 6, "CONFIRMED"),
                1
        );
        LOGGER.info("Created audited booking: " + createdBooking);

        // Read bookings for Session 20
        LOGGER.info("Session 20 bookings count: " + bookingDao.findBySessionId(20).size());

        // Update seat from 6 to 7 with atomic AUDIT_LOG entry
        boolean movedSeat = bookingDao.updateSeat(createdBooking.getBookingId(), 7, 1);
        LOGGER.info("Updated seat to 7: " + movedSeat + " -> " +
                bookingDao.findById(createdBooking.getBookingId()).orElseThrow());

        // Cancel with atomic AUDIT_LOG entry (sets status='CANCELLED', seat_no=NULL)
        boolean cancelled = bookingDao.cancel(createdBooking.getBookingId(), 1);
        LOGGER.info("Cancelled audited booking: " + cancelled + " -> " +
                bookingDao.findById(createdBooking.getBookingId()).orElseThrow());

        LOGGER.info("=== 3. DATABASE CAPACITY ENFORCEMENT PROOF ===");
        // Session 6 (2025-02-07 12:00 Strength) has capacity 8 and is already full (seats 1..8)
        try {
            bookingDao.create(new Booking(4, 6, 8, 9, "CONFIRMED"), 1);
            LOGGER.severe("ERROR: Expected PostgreSQL CHECK constraint to block seat 9!");
        } catch (DataAccessException ex) {
            Throwable cause = ex.getCause();
            String dbReason = cause != null ? cause.getMessage() : "";
            LOGGER.info("PostgreSQL blocked overbooking as expected -> " + ex.getMessage() + " | " + dbReason);
        }
    }
}
