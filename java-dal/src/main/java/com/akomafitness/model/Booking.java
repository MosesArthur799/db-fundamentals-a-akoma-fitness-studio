package com.akomafitness.model;

/** One row of the booking table. */
public class Booking {
    private int bookingId;
    private int memberId;
    private int sessionId;
    private int capacity;
    private Integer seatNo;   // Integer (not int) because a cancelled booking has no seat (NULL)
    private String status;    // 'CONFIRMED' or 'CANCELLED'

    public Booking(int bookingId, int memberId, int sessionId, int capacity, Integer seatNo, String status) {
        this.bookingId = bookingId;
        this.memberId = memberId;
        this.sessionId = sessionId;
        this.capacity = capacity;
        this.seatNo = seatNo;
        this.status = status;
    }

    public int getBookingId() {
        return bookingId;
    }

    public int getMemberId() {
        return memberId;
    }

    public int getSessionId() {
        return sessionId;
    }

    public int getCapacity() {
        return capacity;
    }

    public Integer getSeatNo() {
        return seatNo;
    }

    public String getStatus() {
        return status;
    }

    @Override
    public String toString() {
        return "Booking " + bookingId + ": member " + memberId + ", session " + sessionId
                + ", seat " + seatNo + " of " + capacity + ", " + status;
    }
}
