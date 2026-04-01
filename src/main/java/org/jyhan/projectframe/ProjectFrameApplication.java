package org.jyhan.projectframe;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.concurrent.atomic.AtomicLong;
import java.util.concurrent.Executors;

public final class ProjectFrameApplication {
    private static final AtomicLong HTTP_REQUEST_TOTAL = new AtomicLong();

    private ProjectFrameApplication() {
    }

    public static void main(String[] args) throws IOException {
        int port = Integer.parseInt(System.getenv().getOrDefault("PORT", "8080"));
        String slot = System.getenv().getOrDefault("APP_SLOT", "local");
        String version = System.getenv().getOrDefault("APP_VERSION", "dev");
        String startedAt = Instant.now().toString();

        HttpServer server = HttpServer.create(new InetSocketAddress(port), 0);
        server.createContext("/", exchange -> {
            HTTP_REQUEST_TOTAL.incrementAndGet();
            String body = """
                {
                  "service":"projectFrame",
                  "slot":"%s",
                  "version":"%s",
                  "startedAt":"%s"
                }
                """.formatted(slot, version, startedAt);
            writeJson(exchange, 200, body);
        });
        server.createContext("/health", exchange -> {
            HTTP_REQUEST_TOTAL.incrementAndGet();
            writeJson(exchange, 200, "{\"status\":\"UP\"}");
        });
        server.createContext("/version", exchange -> {
            HTTP_REQUEST_TOTAL.incrementAndGet();
            String body = """
                {
                  "slot":"%s",
                  "version":"%s"
                }
                """.formatted(slot, version);
            writeJson(exchange, 200, body);
        });
        server.createContext("/metrics", exchange -> {
            HTTP_REQUEST_TOTAL.incrementAndGet();
            writeText(exchange, 200, prometheusMetrics(slot, version, startedAt));
        });
        server.setExecutor(Executors.newVirtualThreadPerTaskExecutor());
        Runtime.getRuntime().addShutdownHook(new Thread(() -> server.stop(0)));
        server.start();

        System.out.printf("projectFrame started on port %d, slot=%s, version=%s%n", port, slot, version);
    }

    private static void writeJson(HttpExchange exchange, int statusCode, String body) throws IOException {
        write(exchange, statusCode, body, "application/json; charset=utf-8");
    }

    private static void writeText(HttpExchange exchange, int statusCode, String body) throws IOException {
        write(exchange, statusCode, body, "text/plain; version=0.0.4; charset=utf-8");
    }

    private static void write(HttpExchange exchange, int statusCode, String body, String contentType) throws IOException {
        byte[] response = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", contentType);
        exchange.sendResponseHeaders(statusCode, response.length);
        try (OutputStream outputStream = exchange.getResponseBody()) {
            outputStream.write(response);
        } finally {
            exchange.close();
        }
    }

    private static String prometheusMetrics(String slot, String version, String startedAt) {
        long startedAtEpochSeconds = Instant.parse(startedAt).getEpochSecond();
        return """
            # HELP projectframe_up Application liveness status.
            # TYPE projectframe_up gauge
            projectframe_up{slot="%s",version="%s"} 1
            # HELP projectframe_http_requests_total Total HTTP requests served by the application.
            # TYPE projectframe_http_requests_total counter
            projectframe_http_requests_total{slot="%s",version="%s"} %d
            # HELP projectframe_started_at_seconds Application start time in Unix epoch seconds.
            # TYPE projectframe_started_at_seconds gauge
            projectframe_started_at_seconds{slot="%s",version="%s"} %d
            """.formatted(
            sanitizeLabel(slot),
            sanitizeLabel(version),
            sanitizeLabel(slot),
            sanitizeLabel(version),
            HTTP_REQUEST_TOTAL.get(),
            sanitizeLabel(slot),
            sanitizeLabel(version),
            startedAtEpochSeconds
        );
    }

    private static String sanitizeLabel(String value) {
        return value.replace("\\", "\\\\").replace("\"", "\\\"");
    }
}
