package com.vn.ptpmud_backend;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication
@EnableScheduling
public class PtpmudBackendApplication {

    public static void main(String[] args) {
        SpringApplication.run(PtpmudBackendApplication.class, args);
    }
}
