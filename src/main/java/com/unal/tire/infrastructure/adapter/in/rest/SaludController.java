package com.unal.tire.infrastructure.adapter.in.rest;

import java.util.Map;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Adaptador de entrada REST para verificacion de disponibilidad del servicio.
 */
@RestController
@RequestMapping("/api/v1/salud")
public class SaludController {

    @GetMapping
    public ResponseEntity<Map<String, String>> verificarSalud() {
        return ResponseEntity.ok(Map.of(
                "estado", "OK",
                "servicio", "tire-backend"));
    }
}
