package com.akomafitness.config;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

/**
 * Opens connections to the akoma_fitness database.
 * The password is never written in the code: it is read from the
 * AKOMA_DB_PASSWORD environment variable, which you set in your terminal.
 */
public class DbConfig {

    public static Connection getConnection() throws SQLException {
        String url = System.getenv("AKOMA_DB_URL");
        if (url == null) {
            url = "jdbc:postgresql://localhost:5432/akoma_fitness";
        }

        String user = System.getenv("AKOMA_DB_USER");
        if (user == null) {
            user = "postgres";
        }

        String password = System.getenv("AKOMA_DB_PASSWORD");
        if (password == null) {
            throw new IllegalStateException("Please set the AKOMA_DB_PASSWORD environment variable first.");
        }

        return DriverManager.getConnection(url, user, password);
    }
}
