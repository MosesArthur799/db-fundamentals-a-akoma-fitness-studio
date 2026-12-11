package com.akomafitness.config;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.HashMap;
import java.util.Map;
import java.util.logging.Level;
import java.util.logging.Logger;

public final class DbConfig {
    private static final Logger LOGGER = Logger.getLogger(DbConfig.class.getName());
    // Local development fallbacks only; production deployments must override AKOMA_DB_URL and AKOMA_DB_USER.
    private static final String DEFAULT_URL = "jdbc:postgresql://localhost:5432/akoma_fitness";
    private static final String DEFAULT_USER = "postgres";

    private DbConfig() {
    }

    public static Connection getConnection() throws SQLException {
        Map<String, String> dotEnv = loadDotEnv();
        String url = getConfigValue("AKOMA_DB_URL", dotEnv, DEFAULT_URL);
        String user = getConfigValue("AKOMA_DB_USER", dotEnv, DEFAULT_USER);
        String password = getConfigValue("AKOMA_DB_PASSWORD", dotEnv, null);
        if (password == null || password.isBlank()) {
            throw new IllegalStateException(
                    "Missing AKOMA_DB_PASSWORD. Set it in .env or as an environment variable before running."
            );
        }
        return DriverManager.getConnection(url, user, password);
    }

    private static String getConfigValue(String key, Map<String, String> dotEnv, String fallback) {
        String envVal = System.getenv(key);
        if (envVal != null && !envVal.isBlank()) {
            return envVal;
        }
        String fileVal = dotEnv.get(key);
        if (fileVal != null && !fileVal.isBlank()) {
            return fileVal;
        }
        return fallback;
    }

    private static Map<String, String> loadDotEnv() {
        Map<String, String> values = new HashMap<>();
        // Expects working directory to be either the repository root (.env) or java-dal/ (../.env);
        // process environment variables take precedence if set.
        Path[] candidates = { Path.of(".env"), Path.of("..", ".env") };
        for (Path path : candidates) {
            if (Files.isRegularFile(path)) {
                try {
                    for (String rawLine : Files.readAllLines(path, StandardCharsets.UTF_8)) {
                        String line = rawLine.trim();
                        if (line.isEmpty() || line.startsWith("#")) {
                            continue;
                        }
                        int eq = line.indexOf('=');
                        if (eq <= 0) {
                            continue;
                        }
                        String key = line.substring(0, eq).trim();
                        String val = line.substring(eq + 1).trim();
                        if ((val.startsWith("\"") && val.endsWith("\"")) ||
                                (val.startsWith("'") && val.endsWith("'"))) {
                            val = val.substring(1, val.length() - 1);
                        }
                        values.putIfAbsent(key, val);
                    }
                } catch (IOException ex) {
                    LOGGER.log(Level.WARNING, "Failed to read .env file at " + path + "; falling back to environment variables", ex);
                }
                break;
            }
        }
        return values;
    }
}
