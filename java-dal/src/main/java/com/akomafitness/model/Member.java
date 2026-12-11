package com.akomafitness.model;

public class Member {
    private Integer memberId;
    private String fullName;
    private String email;
    private String phone;

    public Member() {
    }

    public Member(Integer memberId, String fullName, String email, String phone) {
        this.memberId = memberId;
        this.fullName = fullName;
        this.email = email;
        this.phone = phone;
    }

    public Member(String fullName, String email, String phone) {
        this(null, fullName, email, phone);
    }

    public Integer getMemberId() {
        return memberId;
    }

    public void setMemberId(Integer memberId) {
        this.memberId = memberId;
    }

    public String getFullName() {
        return fullName;
    }

    public void setFullName(String fullName) {
        this.fullName = fullName;
    }

    public String getEmail() {
        return email;
    }

    public void setEmail(String email) {
        this.email = email;
    }

    public String getPhone() {
        return phone;
    }

    public void setPhone(String phone) {
        this.phone = phone;
    }

    @Override
    public String toString() {
        return "Member{id=" + memberId + ", fullName='" + fullName + "', email='" + email +
                "', phone='" + phone + "'}";
    }
}
