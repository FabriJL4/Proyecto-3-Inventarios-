-- =====================================================================
-- PRUEBAS FASE 3 (RLS) Y FASE 4 (REPORTES)
-- Pruebas del enunciado: 4, 7, 8, 10, 13, 14
-- Cada prueba corre en su propio bloque DO: cambia al rol correspondiente
-- (SET LOCAL ROLE) y al final se deshace sola (subtransaccion)
-- Hay que haber corrido antes politicasRLS, datosHistoricos y reportes para que sirva.
-- =====================================================================


-- ---------------------------------------------------------------------
-- PRUEBA 4 (db_admin): ejecuta el reporte gerencial sin restricciones
-- ---------------------------------------------------------------------
DO $$
DECLARE r RECORD;
BEGIN
    BEGIN
        SET LOCAL ROLE db_admin;
            RAISE NOTICE 'Prueba 4: db_admin ejecuta sp_reporte_valoracion_reabastecimiento(1, 10.0)';
            RAISE NOTICE 'sku | producto | stock | minimo | optimo | valor_inventario | valor_total_almacen | estado | a_pedir | costo_reposicion';
            FOR r IN SELECT * FROM sp_reporte_valoracion_reabastecimiento(1, 10.0) LOOP
                RAISE NOTICE '% | % | % | % | % | % | % | % | % | %',
                    r.sku, r.producto, r.stock_actual, r.stock_minimo, r.stock_optimo,
                    r.valor_inventario, r.valor_total_almacen, r.estado,
                    r.cantidad_a_pedir, r.costo_estimado_reposicion;
            END LOOP;
        RAISE EXCEPTION USING ERRCODE = 'RB001', MESSAGE = 'fin de prueba';
    EXCEPTION
        WHEN SQLSTATE 'RB001' THEN NULL;   -- deshace los cambios de la prueba
        WHEN OTHERS THEN RAISE NOTICE 'ERROR inesperado: %', SQLERRM;
    END;
END $$;


-- ---------------------------------------------------------------------
-- PRUEBA 7 (inventory_manager): RLS filtra las existencias por almacen
-- ---------------------------------------------------------------------
DO $$
DECLARE r RECORD;
BEGIN
    BEGIN
        SET LOCAL ROLE inventory_manager;
            PERFORM set_config('app.almacenes', '2', true);   -- solo Bodega Norte (ID 2)
            RAISE NOTICE 'Prueba 7: gestor con contexto Almacen 2 consulta existencias (debe ver solo el ID 2)';
            RAISE NOTICE 'id_almacen | almacen | sku | stock_actual';
            FOR r IN
                SELECT e.id_almacen, a.nombre AS almacen, p.sku, e.stock_actual
                FROM existencias e
                JOIN almacenes a ON a.id_almacen = e.id_almacen
                JOIN productos p ON p.id_producto = e.id_producto
                ORDER BY e.id_almacen, p.sku
            LOOP
                RAISE NOTICE '% | % | % | %', r.id_almacen, r.almacen, r.sku, r.stock_actual;
            END LOOP;
        RAISE EXCEPTION USING ERRCODE = 'RB001', MESSAGE = 'fin de prueba';
    EXCEPTION
        WHEN SQLSTATE 'RB001' THEN NULL;   -- deshace los cambios de la prueba
        WHEN OTHERS THEN RAISE NOTICE 'ERROR inesperado: %', SQLERRM;
    END;
END $$;


-- ---------------------------------------------------------------------
-- PRUEBA 8 (inventory_manager): no ve ni modifica filas de otro almacen
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_n INTEGER;
BEGIN
    BEGIN
        SET LOCAL ROLE inventory_manager;
            PERFORM set_config('app.almacenes', '2', true);   -- solo Bodega Norte (ID 2)
            RAISE NOTICE 'Prueba 8: gestor con contexto Almacen 2 intenta tocar el Almacen Central (ID 1)';

            SELECT count(*) INTO v_n FROM existencias WHERE id_almacen = 1;
            RAISE NOTICE 'Filas del Almacen 1 que puede ver: % (esperado 0)', v_n;

            UPDATE existencias SET stock_actual = 0 WHERE id_almacen = 1;
            GET DIAGNOSTICS v_n = ROW_COUNT;
            RAISE NOTICE 'Filas del Almacen 1 que pudo actualizar: % (esperado 0)', v_n;

            BEGIN
                INSERT INTO existencias (id_producto, id_almacen, stock_actual, stock_minimo, stock_optimo)
                VALUES (5, 1, 10, 1, 2);
                RAISE NOTICE 'Prueba fallida: pudo insertar en el Almacen 1';
            EXCEPTION
                WHEN insufficient_privilege THEN
                    RAISE NOTICE 'Insercion bloqueada correctamente: %', SQLERRM;
            END;
        RAISE EXCEPTION USING ERRCODE = 'RB001', MESSAGE = 'fin de prueba';
    EXCEPTION
        WHEN SQLSTATE 'RB001' THEN NULL;   -- deshace los cambios de la prueba
        WHEN OTHERS THEN RAISE NOTICE 'ERROR inesperado: %', SQLERRM;
    END;
END $$;


-- ---------------------------------------------------------------------
-- PRUEBA 10: un rol sin privilegios gerenciales no puede pedir el reporte
-- (se prueba con auditor, que no tiene EXECUTE sobre el reporte 1)
-- ---------------------------------------------------------------------
DO $$
BEGIN
    BEGIN
        SET LOCAL ROLE auditor;
            RAISE NOTICE 'Prueba 10: auditor intenta ejecutar sp_reporte_valoracion_reabastecimiento(1, 10.0)';
            BEGIN
                PERFORM * FROM sp_reporte_valoracion_reabastecimiento(1, 10.0);
                RAISE NOTICE 'Prueba fallida: el auditor pudo ejecutar el reporte';
            EXCEPTION
                WHEN insufficient_privilege THEN
                    RAISE NOTICE 'Acceso denegado correctamente: ERROR: %', SQLERRM;
            END;
        RAISE EXCEPTION USING ERRCODE = 'RB001', MESSAGE = 'fin de prueba';
    EXCEPTION
        WHEN SQLSTATE 'RB001' THEN NULL;   -- deshace los cambios de la prueba
        WHEN OTHERS THEN RAISE NOTICE 'ERROR inesperado: %', SQLERRM;
    END;
END $$;


-- ---------------------------------------------------------------------
-- PRUEBA 13 (auditor): ejecuta el reporte de rotacion (solo lectura)
-- ---------------------------------------------------------------------
DO $$
DECLARE r RECORD;
BEGIN
    BEGIN
        SET LOCAL ROLE auditor;
            RAISE NOTICE 'Prueba 13: auditor ejecuta sp_reporte_rotacion_inventario (Q1 2026, categoria 2)';
            RAISE NOTICE 'sku | producto | categoria | stock_promedio | total_salidas | valor_salidas_usd | promedio_diario | dias_restantes | clasificacion_abc';
            FOR r IN SELECT * FROM sp_reporte_rotacion_inventario('2026-01-01'::DATE, '2026-03-31'::DATE, 2) LOOP
                RAISE NOTICE '% | % | % | % | % | % | % | % | %',
                    r.sku, r.producto, r.categoria, r.stock_promedio,
                    r.total_salidas_unidades, r.valor_total_salidas_usd,
                    r.promedio_diario_salidas, r.dias_inventario_restante, r.clasificacion_abc;
            END LOOP;
        RAISE EXCEPTION USING ERRCODE = 'RB001', MESSAGE = 'fin de prueba';
    EXCEPTION
        WHEN SQLSTATE 'RB001' THEN NULL;   -- deshace los cambios de la prueba
        WHEN OTHERS THEN RAISE NOTICE 'ERROR inesperado: %', SQLERRM;
    END;
END $$;


-- ---------------------------------------------------------------------
-- PRUEBA 14 (auditor): rango de fechas ilogico -> excepcion controlada
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_msg TEXT;
    v_ctx TEXT;
BEGIN
    BEGIN
        SET LOCAL ROLE auditor;
            RAISE NOTICE 'Prueba 14: auditor invoca el reporte con fecha inicio posterior a fecha fin';
            BEGIN
                PERFORM * FROM sp_reporte_rotacion_inventario('2026-05-01'::DATE, '2026-01-01'::DATE, NULL);
            EXCEPTION
                WHEN OTHERS THEN
                    GET STACKED DIAGNOSTICS v_msg = MESSAGE_TEXT, v_ctx = PG_EXCEPTION_CONTEXT;
                    RAISE NOTICE 'ERROR: %', v_msg;
                    RAISE NOTICE 'CONTEXT: %', v_ctx;
            END;
        RAISE EXCEPTION USING ERRCODE = 'RB001', MESSAGE = 'fin de prueba';
    EXCEPTION
        WHEN SQLSTATE 'RB001' THEN NULL;   -- deshace los cambios de la prueba
        WHEN OTHERS THEN RAISE NOTICE 'ERROR inesperado: %', SQLERRM;
    END;
END $$;
