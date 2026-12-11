package com.akomafitness.config;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

public final class DbConfig {
    private static final String DEFAULT_URL = "jdbc:postgresql://localhost:5432/akoma_fitness";
    private static final String DEFAULT_USER = "postgres";

    private DbConfig() {
    }

    public static Connection getConnection() throws SQLException {
        String url = getEnvOrDefault("AKOMA_DB_URL", DEFAULT_URL);
        String user = getEnvOrDefault("AKOMA_DB_USER", DEFAULT_USER);
        String dbCredential = System.getenv("AKOMA_DB_PASSWORD");
        if (dbCredential == null || dbCredential.isBlank()) {
            throw new IllegalStateException(
                    "Missing AKOMA_DB_PASSWORD environment variable. Set it before running the application."
            );
        }
        return DriverManager.getConnection(url, user, dbCredential);
    }

    private static String getEnvOrDefault(String key, String fallback) {
        String val = System.getenv(key);
        return (val == null || val.isBlank()) ? fallback : val;
    }
}