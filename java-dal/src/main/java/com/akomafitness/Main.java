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
                new Member("Kwabena Boateng", "kwabena.test@example.com", "0244009988", "ACTIVE")
        );
        System.out.println("Created: " + createdMember);

        // Read
        Member fetchedMember = memberDao.findById(createdMember.getMemberId()).orElseThrow();
        System.out.println("Read by ID: " + fetchedMember);

        // Update
        boolean updated = memberDao.updatePhoneAndStatus(createdMember.getMemberId(), "0551112233", "PAUSED");
        System.out.println("Updated phone & status: " + updated + " -> " +
                memberDao.findById(createdMember.getMemberId()).orElseThrow());

        // Delete
        boolean deletedMember = memberDao.deleteById(createdMember.getMemberId());
        System.out.println("Deleted temporary member: " + deletedMember);

        System.out.println("\n=== 2. BOOKING CRUD & ATOMIC AUDIT LOG DEMO ===");
        // Create & Delete standalone booking on Session 22 (Feb 28 Virtual Yoga, cap 20)
        Booking tempBooking = bookingDao.create(new Booking(1, 22, 1, "BOOKED", 2));
        System.out.println("Created standalone booking: " + tempBooking);
        boolean deletedBooking = bookingDao.deleteById(tempBooking.getBookingId());
        System.out.println("Deleted standalone booking: " + deletedBooking);

        // Create with atomic AUDIT_LOG entry on Session 21 (Feb 28 18:00 Yoga, cap 12)
        Booking auditedBooking = bookingDao.createWithAudit(
                new Booking(1, 21, 1, "BOOKED", 2),
                2,
                "Front desk booked Ama Darko into Session 21 seat 1 via Java DAL"
        );
        System.out.println("Created audited booking: " + auditedBooking);

        // Read bookings for Session 21
        System.out.println("Session 21 bookings count: " + bookingDao.findBySessionId(21).size());

        // Update status to CANCELLED with atomic AUDIT_LOG entry (frees seat 1)
        boolean cancelled = bookingDao.updateStatusWithAudit(
                auditedBooking.getBookingId(),
                "CANCELLED",
                2,
                "Front desk cancelled Session 21 booking via Java DAL"
        );
        System.out.println("Cancelled audited booking: " + cancelled + " -> " +
                bookingDao.findById(auditedBooking.getBookingId()).orElseThrow());

        System.out.println("\n=== 3. DATABASE CAPACITY ENFORCEMENT PROOF ===");
        // Session 6 (2025-02-07 12:00 Strength) has capacity 8 and is already full (8/8)
        try {
            bookingDao.create(new Booking(4, 6, 9, "BOOKED", 2));
            System.err.println("ERROR: Expected PostgreSQL trigger to block seat 9!");
        } catch (DataAccessException ex) {
            System.out.println("PostgreSQL blocked overbooking as expected -> " + ex.getMessage());
        }
    }
}