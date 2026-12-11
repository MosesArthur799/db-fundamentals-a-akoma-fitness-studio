package com.akomafitness.dao;

import com.akomafitness.model.Member;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class MemberDaoTest {

    private final MemberDao memberDao = new MemberDao();
    private final List<Integer> createdMemberIds = new ArrayList<>();

    @AfterEach
    void cleanupTestMembers() {
        for (Integer memberId : createdMemberIds) {
            memberDao.deleteById(memberId);
        }
        createdMemberIds.clear();
    }

    @Test
    void uppercaseEmailIsRejectedByCheckConstraint() {
        DataAccessException ex = assertThrows(
                DataAccessException.class,
                () -> memberDao.create(new Member("Test Upper", "TEST.UPPER@example.com", "0240000000"))
        );

        SQLException sqlEx = assertInstanceOf(SQLException.class, ex.getCause());
        assertEquals("23514", sqlEx.getSQLState());
    }

    @Test
    void createReadUpdateAndDeleteMember() {
        Member created = memberDao.create(new Member("JUnit Member", "junit.member@example.com", "0241112222"));
        createdMemberIds.add(created.getMemberId());
        assertNotNull(created.getMemberId());

        Member fetched = memberDao.findById(created.getMemberId()).orElseThrow();
        assertEquals("junit.member@example.com", fetched.getEmail());

        assertTrue(memberDao.updatePhone(created.getMemberId(), "0553334444"));
        assertEquals("0553334444", memberDao.findById(created.getMemberId()).orElseThrow().getPhone());

        assertTrue(memberDao.deleteById(created.getMemberId()));
        createdMemberIds.remove(created.getMemberId());
        assertTrue(memberDao.findById(created.getMemberId()).isEmpty());
    }
}
