package com.capstone.clouddevops.controller;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping("/api")
public class DemoController {

    @Value("${app.version:1.0}")
    private String version;

    @Value("${app.health-fail:false}")
    private boolean healthFail;

    @GetMapping("/hello")
    public Map<String, String> hello() {
        return Map.of(
                "application", "Cloud DevOps Demo",
                "version", version,
                "message", "Application is running successfully"
        );
    }

    @GetMapping("/version")
    public Map<String, String> version() {
        return Map.of("application", "Cloud DevOps Demo", "version", version);
    }

    // This endpoint is intentionally controllable for the rollback demonstration.
    @GetMapping("/health")
    public Map<String, String> health() {
        return Map.of(
                "status", healthFail ? "DOWN" : "UP",
                "version", version
        );
    }
}
