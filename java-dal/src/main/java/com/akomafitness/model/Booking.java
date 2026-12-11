package com.akomafitness.model;

import java.time.OffsetDateTime;

public class Booking {
    private Integer bookingId;
    private int memberId;
    private int sessionId;
    private int capacity;
    private Integer seatNo;
    private String status;
    private OffsetDateTime bookedAt;

    public Booking() {
    }

    public Booking(Integer bookingId, int memberId, int sessionId, int capacity, Integer seatNo, String status, OffsetDateTime bookedAt) {
        this.bookingId = bookingId;
        this.memberId = memberId;
        this.sessionId = sessionId;
        this.capacity = capacity;
        this.seatNo = seatNo;
        this.status = status;
        this.bookedAt = bookedAt;
    }

    /**
     * Creates an unsaved booking request; {@code capacity} defaults to {@code 0} and {@code bookedAt}
     * defaults to {@code null} until {@code BookingDao.create} resolves them from the database.
     */
    public Booking(int memberId, int sessionId, Integer seatNo, String status) {
        this(null, memberId, sessionId, 0, seatNo, status, null);
    }

    public Integer getBookingId() {
        return bookingId;
    }

    public void setBookingId(Integer bookingId) {
        this.bookingId = bookingId;
    }

    public int getMemberId() {
        return memberId;
    }

    public void setMemberId(int memberId) {
        this.memberId = memberId;
    }

    public int getSessionId() {
        return sessionId;
    }

    public void setSessionId(int sessionId) {
        this.sessionId = sessionId;
    }

    public int getCapacity() {
        return capacity;
    }

    public void setCapacity(int capacity) {
        this.capacity = capacity;
    }

    public Integer getSeatNo() {
        return seatNo;
    }

    public void setSeatNo(Integer seatNo) {
        this.seatNo = seatNo;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public OffsetDateTime getBookedAt() {
        return bookedAt;
    }

    public void setBookedAt(OffsetDateTime bookedAt) {
        this.bookedAt = bookedAt;
    }

    @Override
    public String toString() {
        return "Booking{id=" + bookingId + ", memberId=" + memberId + ", sessionId=" + sessionId +
                ", capacity=" + capacity + ", seatNo=" + seatNo + ", status='" + status +
                "', bookedAt=" + bookedAt + "}";
    }
}
