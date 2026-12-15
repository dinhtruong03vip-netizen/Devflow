package com.vn.ptpmud_backend.system;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/system")
public class SystemController {

    @GetMapping("/info")
    public SystemInfoResponse getInfo() {
        return new SystemInfoResponse("DevFlow", "Backend is running");
    }

    public record SystemInfoResponse(String application, String message) {}
}
