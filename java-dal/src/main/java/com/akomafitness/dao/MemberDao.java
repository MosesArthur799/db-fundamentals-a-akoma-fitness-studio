package com.akomafitness.dao;

import com.akomafitness.config.DbConfig;
import com.akomafitness.model.Member;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

public class MemberDao {

    public Member create(Member member) {
        String sql = """
                INSERT INTO member (full_name, email, phone)
                VALUES (?, ?, ?)
                RETURNING member_id, full_name, email, phone
                """;
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, member.getFullName());
            ps.setString(2, member.getEmail());
            ps.setString(3, member.getPhone());
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return mapRow(rs);
                }
                throw new IllegalStateException("Insert into member returned no row");
            }
        } catch (SQLException e) {
            throw new DataAccessException(
                    "Failed to create member (SQLState=" + e.getSQLState() + ")",
                    e
            );
        }
    }

    public Optional<Member> findById(int memberId) {
        String sql = "SELECT member_id, full_name, email, phone FROM member WHERE member_id = ?";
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
        String sql = "SELECT member_id, full_name, email, phone FROM member WHERE email = LOWER(?)";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, email);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? Optional.of(mapRow(rs)) : Optional.empty();
            }
        } catch (SQLException e) {
            throw new DataAccessException(
                    "Failed to find member by email (SQLState=" + e.getSQLState() + ")",
                    e
            );
        }
    }

    public List<Member> findAll() {
        String sql = "SELECT member_id, full_name, email, phone FROM member ORDER BY member_id";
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

    public boolean updatePhone(int memberId, String newPhone) {
        String sql = "UPDATE member SET phone = ? WHERE member_id = ?";
        try (Connection conn = DbConfig.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, newPhone);
            ps.setInt(2, memberId);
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
                rs.getObject("member_id", Integer.class),
                rs.getString("full_name"),
                rs.getString("email"),
                rs.getString("phone")
        );
    }
}
