package com.proyecto.servicios.mapper;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.Mockito.mock;

import com.proyecto.servicios.config.CatalogoProperties;
import com.proyecto.servicios.dto.onboarding.PagoServicioResponse;
import com.proyecto.servicios.entity.onboarding.TransaccionPagoEntity;
import com.proyecto.servicios.enums.EstatusTransaccionPago;
import com.proyecto.servicios.enums.MotivoPago;
import com.proyecto.servicios.service.CatalogoPresentacionService;
import com.proyecto.servicios.service.CifradoService;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import org.junit.jupiter.api.Test;

/** Comprobante de una operación rechazada: mensaje, autorización, UPC, fecha enviada y leyenda del producto. */
class PagoServicioMapperComprobanteTest {

    private final PagoServicioMapper mapper = new PagoServicioMapper(mock(CifradoService.class),
            new CatalogoPresentacionService("http://img", new CatalogoProperties()));

    private TransaccionPagoEntity rechazada(String codigo, String texto, MotivoPago motivo) {
        return TransaccionPagoEntity.builder()
                .id(1L).upc("16BKEPJFIA").idServicio(2284).idProducto(14302).monto(new BigDecimal("100.00"))
                .estatus(EstatusTransaccionPago.RECHAZADA).motivo(motivo)
                .codigoRespuesta(codigo).textoRespuesta(texto).numAutorizacion("-1")
                .nombreServicio("Telcel").nombreProducto("Recárgate el cel $100")
                .leyendaProducto("Para aclaraciones llama al *264\ndesde tu Telcel.")
                .payloadSendtx("{\"idProducto\":14302,\"idServicio\":2284,\"telefono\":\"4626537363\","
                        + "\"montoPago\":100.00,\"horaLocal\":\"20261127194403\",\"upc\":\"16BKEPJFIA\"}")
                .fechaTransaccion(LocalDateTime.of(2026, 11, 27, 19, 44, 5))
                .build();
    }

    @Test
    void rechazoDelProveedor_TraeTodoLoDelComprobante() {
        PagoServicioResponse r = mapper.aRespuesta(
                rechazada("-1", "Origen no válido", MotivoPago.RECHAZADO_PROVEEDOR), "695429041188", BigDecimal.TEN);

        assertEquals("Origen no válido", r.getMensajeProveedor());
        assertEquals("-1", r.getNumeroAutorizacion());
        assertEquals("16BKEPJFIA", r.getUpc());
        assertEquals(LocalDateTime.of(2026, 11, 27, 19, 44, 3), r.getFechaEnvio());
        assertEquals("Para aclaraciones llama al *264 desde tu Telcel.", r.getLeyendaProducto());
        assertEquals("Recárgate el cel $100", r.getProducto());
    }

    @Test
    void errorPropioDeGestoPago_NoExponeSuTextoInterno() {
        PagoServicioResponse r = mapper.aRespuesta(rechazada("55",
                "{validationCompleted=false, codigoDispositivo=GPS83-TPV-17, IP=187.140.67.84}", MotivoPago.ERROR_GESTOPAGO),
                "695429041188", BigDecimal.TEN);

        assertNull(r.getMensajeProveedor());
        assertEquals("-1", r.getNumeroAutorizacion());
    }

    @Test
    void errorPropioDeGestoPagoConMensajeLimpio_SeMuestraEnElTicket() {
        PagoServicioResponse r = mapper.aRespuesta(
                rechazada("55", "Origen no válido", MotivoPago.ERROR_GESTOPAGO), "695429041188", BigDecimal.TEN);
        assertEquals("Origen no válido", r.getMensajeProveedor());
    }

    @Test
    void leyendaQueSoloEsElNombreDelServicio_SeTomaDelCatalogo() {
        TransaccionPagoEntity tx = rechazada("55", "Origen no válido", MotivoPago.ERROR_GESTOPAGO);
        tx.setNombreServicio("Telcel");
        tx.setLeyendaProducto("Telcel");
        com.proyecto.servicios.service.CatalogoCacheService catalogo =
                org.mockito.Mockito.mock(com.proyecto.servicios.service.CatalogoCacheService.class);
        com.proyecto.servicios.model.productos.ProductoResponse producto =
                new com.proyecto.servicios.model.productos.ProductoResponse();
        producto.setIdServicio(2284);
        producto.setIdProducto(14302);
        producto.setLegend("Aclaraciones al *111 o al 800 099 0802.");
        org.mockito.Mockito.when(catalogo.productos()).thenReturn(java.util.List.of(producto));
        mapper.setCatalogo(catalogo);

        assertEquals("Aclaraciones al *111 o al 800 099 0802.",
                mapper.aRespuesta(tx, "1", null).getLeyendaProducto());
    }

    @Test
    void volcadoDeDatosOTextoConEtiquetas_NoSeMuestraComoMensaje() {
        assertNull(mapper.aRespuesta(rechazada("-1", "IP=1.2.3.4", MotivoPago.RECHAZADO_PROVEEDOR), "1", null)
                .getMensajeProveedor());
        assertEquals("Origen no válido", mapper.aRespuesta(
                rechazada("-1", "<b>Origen</b> no\tválido", MotivoPago.RECHAZADO_PROVEEDOR), "1", null).getMensajeProveedor());
    }

    @Test
    void pagoConfirmado_NoLlevaLosDatosDelRechazo() {
        TransaccionPagoEntity tx = rechazada("01", "Aprobada", null);
        tx.setEstatus(EstatusTransaccionPago.CONFIRMADA);
        tx.setFolio("0098765");
        PagoServicioResponse r = mapper.aRespuesta(tx, "1", null);

        assertNull(r.getMensajeProveedor());
        assertNull(r.getNumeroAutorizacion());
        assertNull(r.getLeyendaProducto());
        assertEquals(LocalDateTime.of(2026, 11, 27, 19, 44, 3), r.getFechaEnvio());
    }
}
