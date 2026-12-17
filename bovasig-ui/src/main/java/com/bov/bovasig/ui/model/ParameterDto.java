package com.bov.bovasig.ui.model;

public record ParameterDto(
        Long prParPk,
        Long prId,
        String prNume,
        String prValoare1Ro,
        String prValoare2Ro,
        String prValoare3Ro,
        String prValoare1En,
        String prValoare2En,
        String prValoare3En,
        String prCreatDe,
        String prCreatLa,
        String prVerificatDe,
        String prVerificatLa,
        String prDataI
) {}
