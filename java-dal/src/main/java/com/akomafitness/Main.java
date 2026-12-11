package com.akomafitness;

import com.akomafitness.dao.BookingDao;
import com.akomafitness.dao.MemberDao;
import com.akomafitness.model.Member;

import java.sql.SQLException;
import java.util.List;

/**
 * A small demo of the data-access layer.
 * Run it after building the database with sql/01_schema.sql and sql/02_seed.sql.
 */
public class Main {

    public static void main(String[] args) throws SQLException {
        MemberDao memberDao = new MemberDao();
        BookingDao bookingDao = new BookingDao();

        System.out.println("=== 1. MEMBER: create, read, update, delete ===");
        List<Member> members = memberDao.findAll();
        System.out.println("Members in the database: " + members.size());

        int newMemberId = memberDao.create("Kwabena Boateng", "kwabena.test@example.com", "0244009988");
        System.out.println("Created:  " + memberDao.findById(newMemberId));

        memberDao.updatePhone(newMemberId, "0551112233");
        System.out.println("Updated:  " + memberDao.findById(newMemberId));

        memberDao.delete(newMemberId);
        System.out.println("Deleted:  member " + newMemberId + " -> " + memberDao.findById(newMemberId));

        System.out.println();
        System.out.println("=== 2. BOOKING: create, read, update, cancel (each one is audited) ===");
        // Session 20 is Strength on 2025-02-27, capacity 8. Seats 1-5 are taken, so seat 6 is free.
        // Member 1 is Ama Darko. Staff 1 is Esi at the front desk.
        int bookingId = bookingDao.create(1, 20, 6, 1);
        System.out.println("Created:   " + bookingDao.findById(bookingId));
        System.out.println("Session 20 now has " + bookingDao.findBySession(20).size() + " bookings (cancelled ones included)");

        bookingDao.changeSeat(bookingId, 7, 1);
        System.out.println("Updated:   " + bookingDao.findById(bookingId));

        bookingDao.cancel(bookingId, 1);
        System.out.println("Cancelled: " + bookingDao.findById(bookingId));

        System.out.println();
        System.out.println("=== 3. OVERBOOKING IS REFUSED BY THE DATABASE ===");
        // Session 6 is Strength on 2025-02-07. All 8 seats are taken.
        try {
            bookingDao.create(4, 6, 9, 1);
            System.out.println("PROBLEM: the 9th booking was accepted!");
        } catch (SQLException e) {
            System.out.println("Refused, as expected: " + e.getMessage());
        }
    }
}
