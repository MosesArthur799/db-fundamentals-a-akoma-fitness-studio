package com.akomafitness;

import com.akomafitness.dao.BookingDao;
import com.akomafitness.dao.DataAccessException;
import com.akomafitness.dao.MemberDao;
import com.akomafitness.model.Booking;
import com.akomafitness.model.Member;

import java.util.List;

public class Main {
    public static void main(String[] args) {
        MemberDao memberDao = new MemberDao();
        BookingDao bookingDao = new BookingDao();

        System.out.println("=== 1. MEMBER CRUD DEMO ===");
        List<Member> existingMembers = memberDao.findAll();
        System.out.println("Initial seeded member count: " + existingMembers.size());

        // Create
        Member createdMember = memberDao.create(
                new Member("Kwabena Boateng", "kwabena.test@example.com", "0244009988")
        );
        System.out.println("Created: " + createdMember);

        // Read
        Member fetchedMember = memberDao.findById(createdMember.getMemberId()).orElseThrow();
        System.out.println("Read by ID: " + fetchedMember);

        // Update
        boolean updated = memberDao.updatePhone(createdMember.getMemberId(), "0551112233");
        System.out.println("Updated phone: " + updated + " -> " +
                memberDao.findById(createdMember.getMemberId()).orElseThrow());

        // Delete
        boolean deletedMember = memberDao.deleteById(createdMember.getMemberId());
        System.out.println("Deleted temporary member: " + deletedMember);

        System.out.println("\n=== 2. BOOKING CRUD & ATOMIC AUDIT LOG DEMO ===");
        // Session 20 (2025-02-27 07:00 Strength, capacity 8) has 5 confirmed bookings (seats 1..5); seats 6..8 are free.
        // Staff ID 1 is Esi (FRONT_DESK). Member ID 1 is Ama Darko.
        Booking createdBooking = bookingDao.create(
                new Booking(1, 20, 8, 6, "CONFIRMED"),
                1
        );
        System.out.println("Created audited booking: " + createdBooking);

        // Read bookings for Session 20
        System.out.println("Session 20 bookings count: " + bookingDao.findBySessionId(20).size());

        // Update seat from 6 to 7 with atomic AUDIT_LOG entry
        boolean movedSeat = bookingDao.updateSeat(createdBooking.getBookingId(), 7, 1);
        System.out.println("Updated seat to 7: " + movedSeat + " -> " +
                bookingDao.findById(createdBooking.getBookingId()).orElseThrow());

        // Cancel with atomic AUDIT_LOG entry (sets status='CANCELLED', seat_no=NULL)
        boolean cancelled = bookingDao.cancel(createdBooking.getBookingId(), 1);
        System.out.println("Cancelled audited booking: " + cancelled + " -> " +
                bookingDao.findById(createdBooking.getBookingId()).orElseThrow());

        System.out.println("\n=== 3. DATABASE CAPACITY ENFORCEMENT PROOF ===");
        // Session 6 (2025-02-07 12:00 Strength) has capacity 8 and is already full (seats 1..8)
        try {
            bookingDao.create(new Booking(4, 6, 8, 9, "CONFIRMED"), 1);
            System.err.println("ERROR: Expected PostgreSQL CHECK constraint to block seat 9!");
        } catch (DataAccessException ex) {
            System.out.println("PostgreSQL blocked overbooking as expected -> " + ex.getMessage());
        }
    }
}
