package com.akomafitness.model;

/** One row of the member table. */
public class Member {
    private int memberId;
    private String fullName;
    private String email;
    private String phone;

    public Member(int memberId, String fullName, String email, String phone) {
        this.memberId = memberId;
        this.fullName = fullName;
        this.email = email;
        this.phone = phone;
    }

    public int getMemberId() {
        return memberId;
    }

    public String getFullName() {
        return fullName;
    }

    public String getEmail() {
        return email;
    }

    public String getPhone() {
        return phone;
    }

    @Override
    public String toString() {
        return "Member " + memberId + ": " + fullName + ", " + email + ", " + phone;
    }
}
