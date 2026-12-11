package com.akomafitness.dao;

import com.akomafitness.config.DbConfig;
import com.akomafitness.model.Member;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

public class MemberDao {

    public Member create(Member member) {
        String sql = """
                INSERT INTO member (full_name, email, phone, status)
                VALUES (?, LOWER(?), ?, ?)
                RETURNING member_id, full_name, email, phone, status, joined_at
                """;
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, member.getFullName());
            ps.setString(2, member.getEmail());
            ps.setString(3, member.getPhone());
            ps.setString(4, member.getStatus());
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return mapRow(rs);
                }
                throw new IllegalStateException("Insert into member returned no row");
            }
        } catch (SQLException e) {
            throw new DataAccessException("Failed to create member: " + member.getEmail(), e);
        }
    }

    public Optional<Member> findById(int memberId) {
        String sql = "SELECT member_id, full_name, email, phone, status, joined_at FROM member WHERE member_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, memberId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? Optional.of(mapRow(rs)) : Optional.empty();
            }
        } catch (SQLException e) {
            throw new DataAccessException("Failed to find member by id: " + memberId, e);
        }
    }

    public Optional<Member> findByEmail(String email) {
        String sql = "SELECT member_id, full_name, email, phone, status, joined_at FROM member WHERE email = LOWER(?)";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, email);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? Optional.of(mapRow(rs)) : Optional.empty();
            }
        } catch (SQLException e) {
            throw new DataAccessException("Failed to find member by email: " + email, e);
        }
    }

    public List<Member> findAll() {
        String sql = "SELECT member_id, full_name, email, phone, status, joined_at FROM member ORDER BY member_id";
        List<Member> members = new ArrayList<>();
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                members.add(mapRow(rs));
            }
            return members;
        } catch (SQLException e) {
            throw new DataAccessException("Failed to list members", e);
        }
    }

    public boolean updatePhoneAndStatus(int memberId, String newPhone, String newStatus) {
        String sql = "UPDATE member SET phone = ?, status = ? WHERE member_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, newPhone);
            ps.setString(2, newStatus);
            ps.setInt(3, memberId);
            return ps.executeUpdate() == 1;
        } catch (SQLException e) {
            throw new DataAccessException("Failed to update member id: " + memberId, e);
        }
    }

    public boolean deleteById(int memberId) {
        String sql = "DELETE FROM member WHERE member_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, memberId);
            return ps.executeUpdate() == 1;
        } catch (SQLException e) {
            throw new DataAccessException("Failed to delete member id: " + memberId, e);
        }
    }

    private Member mapRow(ResultSet rs) throws SQLException {
        return new Member(
                rs.getInt("member_id"),
                rs.getString("full_name"),
                rs.getString("email"),
                rs.getString("phone"),
                rs.getString("status"),
                rs.getObject("joined_at", OffsetDateTime.class)
        );
    }
}