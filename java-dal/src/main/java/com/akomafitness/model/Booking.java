package com.akomafitness.model;

import java.time.OffsetDateTime;

public class Booking {
    private Integer bookingId;
    private int memberId;
    private int sessionId;
    private int seatNo;
    private String status;
    private int bookedBy;
    private OffsetDateTime bookedAt;

    public Booking() {
    }

    public Booking(Integer bookingId, int memberId, int sessionId, int seatNo, String status, int bookedBy, OffsetDateTime bookedAt) {
        this.bookingId = bookingId;
        this.memberId = memberId;
        this.sessionId = sessionId;
        this.seatNo = seatNo;
        this.status = status;
        this.bookedBy = bookedBy;
        this.bookedAt = bookedAt;
    }

    public Booking(int memberId, int sessionId, int seatNo, String status, int bookedBy) {
        this(null, memberId, sessionId, seatNo, status, bookedBy, null);
    }

    public Integer getBookingId() { return bookingId; }
    public void setBookingId(Integer bookingId) { this.bookingId = bookingId; }

    public int getMemberId() { return memberId; }
    public void setMemberId(int memberId) { this.memberId = memberId; }

    public int getSessionId() { return sessionId; }
    public void setSessionId(int sessionId) { this.sessionId = sessionId; }

    public int getSeatNo() { return seatNo; }
    public void setSeatNo(int seatNo) { this.seatNo = seatNo; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }

    public int getBookedBy() { return bookedBy; }
    public void setBookedBy(int bookedBy) { this.bookedBy = bookedBy; }

    public OffsetDateTime getBookedAt() { return bookedAt; }
    public void setBookedAt(OffsetDateTime bookedAt) { this.bookedAt = bookedAt; }

    @Override
    public String toString() {
        return "Booking{id=" + bookingId + ", memberId=" + memberId + ", sessionId=" + sessionId +
               ", seatNo=" + seatNo + ", status='" + status + "', bookedBy=" + bookedBy +
               ", bookedAt=" + bookedAt + "}";
    }
}