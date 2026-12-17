package com.bov.bovasig.ui;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;

@SpringBootApplication
@ConfigurationPropertiesScan
public class BovasigUiApplication {

    public static void main(String[] args) {
        SpringApplication.run(BovasigUiApplication.class, args);
    }
}
