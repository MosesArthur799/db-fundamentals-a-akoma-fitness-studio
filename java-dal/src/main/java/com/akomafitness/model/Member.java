package com.akomafitness.model;

import java.time.OffsetDateTime;

public class Member {
    private Integer memberId;
    private String fullName;
    private String email;
    private String phone;
    private String status;
    private OffsetDateTime joinedAt;

    public Member() {
    }

    public Member(Integer memberId, String fullName, String email, String phone, String status, OffsetDateTime joinedAt) {
        this.memberId = memberId;
        this.fullName = fullName;
        this.email = email;
        this.phone = phone;
        this.status = status;
        this.joinedAt = joinedAt;
    }

    public Member(String fullName, String email, String phone, String status) {
        this(null, fullName, email, phone, status, null);
    }

    public Integer getMemberId() { return memberId; }
    public void setMemberId(Integer memberId) { this.memberId = memberId; }

    public String getFullName() { return fullName; }
    public void setFullName(String fullName) { this.fullName = fullName; }

    public String getEmail() { return email; }
    public void setEmail(String email) { this.email = email; }

    public String getPhone() { return phone; }
    public void setPhone(String phone) { this.phone = phone; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }

    public OffsetDateTime getJoinedAt() { return joinedAt; }
    public void setJoinedAt(OffsetDateTime joinedAt) { this.joinedAt = joinedAt; }

    @Override
    public String toString() {
        return "Member{id=" + memberId + ", fullName='" + fullName + "', email='" + email +
               "', phone='" + phone + "', status='" + status + "', joinedAt=" + joinedAt + "}";
    }
}