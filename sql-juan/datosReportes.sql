-- =====================================================================
-- DATOS HISTÓRICOS PARA LOS REPORTES (primer trimestre de 2026)
-- Movimientos de ENTRADA y SALIDA entre enero y marzo de 2026, para que
-- el reporte de rotación tenga datos que analizar.
--   SALIDAS: guardan el precio de venta. ENTRADAS: guardan el costo.
-- =====================================================================

INSERT INTO movimientos_inventario (
    id_producto, id_almacen, fecha_movimiento, tipo_movimiento,
    cantidad, saldo_posterior, valor_unitario
)
SELECT
    p.id_producto,
    a.id_almacen,
    d.fecha,
    d.tipo,
    d.cantidad,
    d.saldo,
    CASE WHEN d.tipo = 'SALIDA' THEN p.precio_venta ELSE p.costo_unitario END
FROM (
    VALUES
        -- ELE-101 Monitor (Almacen Central): 9 salidas de 5 = 45 unidades
        ('ELE-101','Almacén Central', TIMESTAMP '2026-01-05 10:15', 'SALIDA',   5, 22),
        ('ELE-101','Almacén Central', TIMESTAMP '2026-01-12 11:30', 'SALIDA',   5, 17),
        ('ELE-101','Almacén Central', TIMESTAMP '2026-01-20 09:45', 'SALIDA',   5, 12),
        ('ELE-101','Almacén Central', TIMESTAMP '2026-01-28 16:20', 'SALIDA',   5,  7),
        ('ELE-101','Almacén Central', TIMESTAMP '2026-02-04 08:30', 'ENTRADA', 25, 32),
        ('ELE-101','Almacén Central', TIMESTAMP '2026-02-10 13:10', 'SALIDA',   5, 27),
        ('ELE-101','Almacén Central', TIMESTAMP '2026-02-18 17:40', 'SALIDA',   5, 22),
        ('ELE-101','Almacén Central', TIMESTAMP '2026-02-26 12:05', 'SALIDA',   5, 17),
        ('ELE-101','Almacén Central', TIMESTAMP '2026-03-05 14:25', 'SALIDA',   5, 12),
        ('ELE-101','Almacén Central', TIMESTAMP '2026-03-12 10:50', 'SALIDA',   5,  7),
        -- ELE-102 Teclado (Almacen Central): 7 salidas de 4 = 28 unidades
        ('ELE-102','Almacén Central', TIMESTAMP '2026-01-08 09:00', 'SALIDA',   4, 26),
        ('ELE-102','Almacén Central', TIMESTAMP '2026-01-22 15:15', 'SALIDA',   4, 22),
        ('ELE-102','Almacén Central', TIMESTAMP '2026-02-03 11:45', 'SALIDA',   4, 18),
        ('ELE-102','Almacén Central', TIMESTAMP '2026-02-15 10:00', 'SALIDA',   4, 14),
        ('ELE-102','Almacén Central', TIMESTAMP '2026-02-27 16:30', 'SALIDA',   4, 10),
        ('ELE-102','Almacén Central', TIMESTAMP '2026-03-10 12:20', 'SALIDA',   4,  6),
        ('ELE-102','Almacén Central', TIMESTAMP '2026-03-24 09:35', 'SALIDA',   4,  2),
        -- OFF-201 Silla (Almacen Central): 3 salidas de 4 = 12 unidades
        ('OFF-201','Almacén Central', TIMESTAMP '2026-01-15 10:10', 'SALIDA',   4, 16),
        ('OFF-201','Almacén Central', TIMESTAMP '2026-02-12 14:00', 'SALIDA',   4, 12),
        ('OFF-201','Almacén Central', TIMESTAMP '2026-03-18 11:20', 'SALIDA',   4,  8),
        -- OFF-202 Escritorio: sin salidas en el trimestre (caso sin rotacion)
        -- ACC-301 Mousepad (Bodega Norte): 6 salidas de 10 = 60 unidades
        ('ACC-301','Bodega Norte',    TIMESTAMP '2026-01-07 10:00', 'SALIDA',  10, 90),
        ('ACC-301','Bodega Norte',    TIMESTAMP '2026-01-21 10:00', 'SALIDA',  10, 80),
        ('ACC-301','Bodega Norte',    TIMESTAMP '2026-02-05 10:00', 'SALIDA',  10, 70),
        ('ACC-301','Bodega Norte',    TIMESTAMP '2026-02-19 10:00', 'SALIDA',  10, 60),
        ('ACC-301','Bodega Norte',    TIMESTAMP '2026-03-06 10:00', 'SALIDA',  10, 50),
        ('ACC-301','Bodega Norte',    TIMESTAMP '2026-03-20 10:00', 'SALIDA',  10, 40),
        -- ACC-302 Cable (Bodega Norte): 2 salidas de 5 = 10 unidades
        ('ACC-302','Bodega Norte',    TIMESTAMP '2026-02-09 15:00', 'SALIDA',   5, 30),
        ('ACC-302','Bodega Norte',    TIMESTAMP '2026-03-09 15:00', 'SALIDA',   5, 25)
) AS d (sku, almacen, fecha, tipo, cantidad, saldo)
JOIN productos AS p ON p.sku = d.sku
JOIN almacenes AS a ON a.nombre = d.almacen; 
