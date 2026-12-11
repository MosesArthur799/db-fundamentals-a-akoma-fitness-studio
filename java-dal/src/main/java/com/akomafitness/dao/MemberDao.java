package com.akomafitness.dao;

import com.akomafitness.config.DbConfig;
import com.akomafitness.model.Member;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;

/**
 * Create, read, update and delete for the member table.
 * Every query uses ? placeholders, and every connection, statement and
 * result set is closed automatically by try-with-resources.
 */
public class MemberDao {

    /** CREATE: inserts a new member and returns the new member_id. */
    public int create(String fullName, String email, String phone) throws SQLException {
        String sql = "INSERT INTO member (full_name, email, phone) VALUES (?, ?, ?)";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
            ps.setString(1, fullName);
            ps.setString(2, email);
            ps.setString(3, phone);
            ps.executeUpdate();

            try (ResultSet keys = ps.getGeneratedKeys()) {
                keys.next();
                return keys.getInt(1);
            }
        }
    }

    /** READ one: returns the member, or null if there is no member with that id. */
    public Member findById(int memberId) throws SQLException {
        String sql = "SELECT member_id, full_name, email, phone FROM member WHERE member_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, memberId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return toMember(rs);
                }
                return null;
            }
        }
    }

    /** READ all: returns every member. */
    public List<Member> findAll() throws SQLException {
        String sql = "SELECT member_id, full_name, email, phone FROM member ORDER BY member_id";
        List<Member> members = new ArrayList<>();
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                members.add(toMember(rs));
            }
        }
        return members;
    }

    /** UPDATE: changes a member's phone number. Returns true if a row was changed. */
    public boolean updatePhone(int memberId, String newPhone) throws SQLException {
        String sql = "UPDATE member SET phone = ? WHERE member_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, newPhone);
            ps.setInt(2, memberId);
            return ps.executeUpdate() == 1;
        }
    }

    /**
     * DELETE: removes a member. Returns true if a row was deleted.
     * PostgreSQL refuses this (ON DELETE RESTRICT) if the member has bookings or plans,
     * so a member's history can never be lost by accident.
     */
    public boolean delete(int memberId) throws SQLException {
        String sql = "DELETE FROM member WHERE member_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, memberId);
            return ps.executeUpdate() == 1;
        }
    }

    /** Turns the current row of a ResultSet into a Member object. */
    private Member toMember(ResultSet rs) throws SQLException {
        return new Member(
                rs.getInt("member_id"),
                rs.getString("full_name"),
                rs.getString("email"),
                rs.getString("phone"));
    }
}
