-- =====================================================================
-- FASE 4: REPORTERÍA (PostgreSQL / PL/pgSQL)
-- Los reportes se implementan como FUNCTION ... RETURNS TABLE, para
-- invocarlos con SELECT * FROM
-- Son SECURITY INVOKER: respetan los permisos y el RLS de quien las llama.
-- =====================================================================

-- 0. Preparacion

-- Bitacora de reportes generados (trazabilidad gerencial)
CREATE TABLE IF NOT EXISTS bitacora_reportes (
    id_bitacora      INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre_reporte   TEXT NOT NULL,
    parametros       TEXT,
    usuario          TEXT NOT NULL DEFAULT CURRENT_USER,
    fecha_ejecucion  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    filas_devueltas  INTEGER NOT NULL CHECK (filas_devueltas >= 0)
);
ALTER TABLE bitacora_reportes OWNER TO db_admin;

-- Indice para que el filtro por rango de fechas no recorra toda la tabla
CREATE INDEX IF NOT EXISTS ix_mov_fecha_producto
    ON movimientos_inventario (fecha_movimiento, id_producto);

-- Permisos extra que necesita el reporte 2 para correr con SECURITY INVOKER
-- (el auditor solo tenia productos, almacenes y movimientos)
GRANT SELECT ON categorias, subcategorias, existencias TO auditor;

-- Quien ejecuta un reporte deja huella en la bitacora (unico INSERT del auditor)
GRANT SELECT, INSERT ON bitacora_reportes TO auditor, inventory_manager;


-- =====================================================================
-- REPORTE 1: Valoracion de inventario y reabastecimiento
-- sp_reporte_valoracion_reabastecimiento(almacen, margen)
-- =====================================================================
CREATE OR REPLACE FUNCTION sp_reporte_valoracion_reabastecimiento(
    p_id_almacen    INTEGER      DEFAULT NULL,   -- NULL = todos los almacenes visibles
    p_margen_alerta NUMERIC(5,2) DEFAULT 0       -- % extra sobre el minimo
)
RETURNS TABLE (
    almacen                   TEXT,
    sku                       TEXT,
    producto                  TEXT,
    stock_actual              INTEGER,
    stock_minimo              INTEGER,
    stock_optimo              INTEGER,
    unidades_pendientes       INTEGER,
    costo_unitario            NUMERIC(12,2),
    valor_inventario          NUMERIC(14,2),
    valor_total_almacen       NUMERIC(14,2),
    estado                    TEXT,
    cantidad_a_pedir          INTEGER,
    costo_estimado_reposicion NUMERIC(14,2)
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
#variable_conflict use_column
DECLARE
    v_margen NUMERIC(5,2);
BEGIN
    -- 1. Validar parametros (fuera del bloque protegido para que el mensaje salga limpio)
    v_margen := COALESCE(p_margen_alerta, 0);

    IF v_margen < 0 THEN
        RAISE EXCEPTION 'El margen de alerta (%) no puede ser negativo. Operación cancelada.', v_margen;
    END IF;

    IF p_id_almacen IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM almacenes a WHERE a.id_almacen = p_id_almacen) THEN
        RAISE EXCEPTION 'El almacén % no existe. Operación cancelada.', p_id_almacen;
    END IF;

    -- 2. Calculo en varios pasos con tabla temporal (TRY...CATCH = EXCEPTION)
    BEGIN
        CREATE TEMP TABLE tmp_valoracion (
            almacen                   TEXT,
            sku                       TEXT,
            producto                  TEXT,
            stock_actual              INTEGER,
            stock_minimo              INTEGER,
            stock_optimo              INTEGER,
            unidades_pendientes       INTEGER,
            costo_unitario            NUMERIC(12,2),
            valor_inventario          NUMERIC(14,2),
            estado                    TEXT,
            prioridad                 INTEGER,
            cantidad_a_pedir          INTEGER,
            costo_estimado_reposicion NUMERIC(14,2)
        ) ON COMMIT DROP;

        -- Paso A: cargar lo que el usuario puede ver (aqui actua el RLS)
        INSERT INTO tmp_valoracion (
            almacen, sku, producto, stock_actual, stock_minimo, stock_optimo,
            unidades_pendientes, costo_unitario, valor_inventario
        )
        SELECT al.nombre, p.sku, p.nombre, e.stock_actual, e.stock_minimo,
               e.stock_optimo, e.unidades_pendientes, p.costo_unitario,
               e.stock_actual * p.costo_unitario
        FROM existencias e
        JOIN productos p  ON p.id_producto = e.id_producto
        JOIN almacenes al ON al.id_almacen = e.id_almacen
        WHERE p_id_almacen IS NULL OR e.id_almacen = p_id_almacen;

        -- Paso B: clasificar la criticidad
        UPDATE tmp_valoracion
        SET estado = CASE
                WHEN stock_actual = 0
                    THEN 'Agotado'
                WHEN stock_actual + unidades_pendientes <= stock_minimo
                    THEN 'Crítico'
                WHEN stock_actual + unidades_pendientes <= stock_minimo * (1 + v_margen / 100.0)
                    THEN 'En riesgo'
                ELSE 'Óptimo'
            END;

        UPDATE tmp_valoracion
        SET prioridad = CASE estado
                WHEN 'Agotado'   THEN 1
                WHEN 'Crítico'   THEN 2
                WHEN 'En riesgo' THEN 3
                ELSE 4
            END;

        -- Paso C: cuanto pedir y cuanto cuesta (se descuenta lo que ya viene en camino)
        UPDATE tmp_valoracion
        SET cantidad_a_pedir = CASE
                WHEN estado = 'Óptimo' THEN 0
                ELSE GREATEST(stock_optimo - (stock_actual + unidades_pendientes), 0)
            END;

        UPDATE tmp_valoracion
        SET costo_estimado_reposicion = cantidad_a_pedir * costo_unitario;

        -- Paso D: devolver ordenado por prioridad de abastecimiento
        RETURN QUERY
        SELECT t.almacen, t.sku, t.producto, t.stock_actual, t.stock_minimo,
               t.stock_optimo, t.unidades_pendientes, t.costo_unitario,
               t.valor_inventario,
               SUM(t.valor_inventario) OVER (PARTITION BY t.almacen)::NUMERIC(14,2),
               t.estado, t.cantidad_a_pedir, t.costo_estimado_reposicion
        FROM tmp_valoracion t
        ORDER BY t.prioridad, t.costo_estimado_reposicion DESC, t.almacen, t.sku;

        DROP TABLE IF EXISTS tmp_valoracion;

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE EXCEPTION 'Permiso insuficiente para generar el reporte: %', SQLERRM;
        WHEN OTHERS THEN
            RAISE EXCEPTION 'Error inesperado en sp_reporte_valoracion_reabastecimiento: % (SQLSTATE %)',
                SQLERRM, SQLSTATE;
    END;
END;
$$;

-- Solo roles gerenciales: el reporte maneja costos y presupuestos
REVOKE EXECUTE ON FUNCTION sp_reporte_valoracion_reabastecimiento(INTEGER, NUMERIC) FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION sp_reporte_valoracion_reabastecimiento(INTEGER, NUMERIC)
    TO db_admin, inventory_manager;


-- =====================================================================
-- REPORTE 2: Rotacion de inventario en un rango de fechas
-- sp_reporte_rotacion_inventario(fecha_inicio, fecha_fin, categoria)
-- =====================================================================
CREATE OR REPLACE FUNCTION sp_reporte_rotacion_inventario(
    p_fecha_inicio DATE,
    p_fecha_fin    DATE,
    p_id_categoria INTEGER DEFAULT NULL
)
RETURNS TABLE (
    sku                      TEXT,
    producto                 TEXT,
    categoria                TEXT,
    stock_promedio           NUMERIC(12,1),
    total_salidas_unidades   INTEGER,
    valor_total_salidas_usd  NUMERIC(14,2),
    promedio_diario_salidas  NUMERIC(10,2),
    dias_inventario_restante INTEGER,
    clasificacion_abc        TEXT
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
#variable_conflict use_column
DECLARE v_dias INTEGER; v_filas INTEGER;
BEGIN
    IF p_fecha_inicio > p_fecha_fin THEN
        RAISE EXCEPTION 'La fecha de inicio (%) no puede ser posterior a la fecha fin (%). Operación cancelada.',
            to_char(p_fecha_inicio, 'YYYY-MM-DD'), to_char(p_fecha_fin, 'YYYY-MM-DD');
    END IF;

    IF p_fecha_inicio IS NULL OR p_fecha_fin IS NULL THEN
        RAISE EXCEPTION 'Las fechas de inicio y fin son obligatorias. Operación cancelada.';
    END IF;

    IF p_id_categoria IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM categorias c WHERE c.id_categoria = p_id_categoria) THEN
        RAISE EXCEPTION 'La categoría % no existe. Operación cancelada.', p_id_categoria;
    END IF;

    v_dias := (p_fecha_fin - p_fecha_inicio) + 1;   -- dias del periodo, ambos extremos incluidos

    BEGIN
        CREATE TEMP TABLE tmp_rotacion (
            sku                      TEXT,
            producto                 TEXT,
            categoria                TEXT,
            stock_actual             INTEGER,
            stock_promedio           NUMERIC(12,1),
            total_salidas_unidades   INTEGER,
            valor_total_salidas_usd  NUMERIC(14,2),
            promedio_diario_salidas  NUMERIC(10,4),
            dias_inventario_restante INTEGER,
            clasificacion_abc        TEXT
        ) ON COMMIT DROP;

        -- Paso A: agregaciones por producto (el RLS filtra movimientos y existencias)
        INSERT INTO tmp_rotacion (
            sku, producto, categoria, stock_actual, stock_promedio,
            total_salidas_unidades, valor_total_salidas_usd
        )
        SELECT
            p.sku, p.nombre, c.nombre,
            COALESCE(st.stock_actual, 0),
            ROUND(COALESCE(st.stock_promedio, 0), 1),
            COALESCE(sa.unidades, 0),
            COALESCE(sa.valor, 0)
        FROM productos p
        JOIN subcategorias sc ON sc.id_subcategoria = p.id_subcategoria
        JOIN categorias c     ON c.id_categoria     = sc.id_categoria
        LEFT JOIN (
            SELECT m.id_producto,
                   SUM(m.cantidad)::INTEGER AS unidades,
                   SUM(m.cantidad * COALESCE(m.valor_unitario, pr.precio_venta)) AS valor
            FROM movimientos_inventario m
            JOIN productos pr ON pr.id_producto = m.id_producto
            WHERE m.tipo_movimiento = 'SALIDA'
              AND m.fecha_movimiento >= p_fecha_inicio
              AND m.fecha_movimiento <  p_fecha_fin + 1
            GROUP BY m.id_producto
        ) sa ON sa.id_producto = p.id_producto
        JOIN (
            -- stock promedio = promedio de los saldos del periodo en cada almacen
            -- (si no hubo movimientos con saldo, se usa el stock actual)
            SELECT e.id_producto,
                   SUM(e.stock_actual) AS stock_actual,
                   SUM(COALESCE(sp.prom, e.stock_actual)) AS stock_promedio
            FROM existencias e
            LEFT JOIN (
                SELECT m.id_producto, m.id_almacen, AVG(m.saldo_posterior) AS prom
                FROM movimientos_inventario m
                WHERE m.saldo_posterior IS NOT NULL
                  AND m.fecha_movimiento >= p_fecha_inicio
                  AND m.fecha_movimiento <  p_fecha_fin + 1
                GROUP BY m.id_producto, m.id_almacen
            ) sp ON sp.id_producto = e.id_producto AND sp.id_almacen = e.id_almacen
            GROUP BY e.id_producto
        ) st ON st.id_producto = p.id_producto
        WHERE p_id_categoria IS NULL OR c.id_categoria = p_id_categoria;

        -- Paso B: promedio diario y dias de inventario restante
        -- NULLIF evita dividir entre cero; 9999 = sin salidas, el inventario no se agota
        UPDATE tmp_rotacion
        SET promedio_diario_salidas = total_salidas_unidades::NUMERIC / v_dias;

        UPDATE tmp_rotacion
        SET dias_inventario_restante = COALESCE(
                ROUND(stock_actual / NULLIF(promedio_diario_salidas, 0))::INTEGER,
                9999);

        -- Paso C: clasificacion ABC (Pareto sobre el valor de salidas)
        UPDATE tmp_rotacion t
        SET clasificacion_abc = CASE
                WHEN r.total = 0                          THEN 'Clase C (Baja Rotación)'
                WHEN (r.acum - r.valor) / r.total < 0.80  THEN 'Clase A (Alta Rotación)'
                WHEN (r.acum - r.valor) / r.total < 0.95  THEN 'Clase B (Rotación Media)'
                ELSE 'Clase C (Baja Rotación)'
            END
        FROM (
            SELECT sku,
                   valor_total_salidas_usd AS valor,
                   SUM(valor_total_salidas_usd) OVER (ORDER BY valor_total_salidas_usd DESC, sku) AS acum,
                   SUM(valor_total_salidas_usd) OVER () AS total
            FROM tmp_rotacion
        ) r
        WHERE r.sku = t.sku;

        GET DIAGNOSTICS v_filas = ROW_COUNT;

        -- Paso D: dejar huella en la bitacora de reportes
        INSERT INTO bitacora_reportes (nombre_reporte, parametros, filas_devueltas)
        VALUES ('sp_reporte_rotacion_inventario',
                format('%s a %s, categoria %s', p_fecha_inicio, p_fecha_fin,
                       COALESCE(p_id_categoria::TEXT, 'todas')),
                v_filas);

        RETURN QUERY
        SELECT t.sku, t.producto, t.categoria, t.stock_promedio,
               t.total_salidas_unidades, t.valor_total_salidas_usd,
               ROUND(t.promedio_diario_salidas, 2)::NUMERIC(10,2),
               t.dias_inventario_restante, t.clasificacion_abc
        FROM tmp_rotacion t
        ORDER BY t.valor_total_salidas_usd DESC, t.sku;

        DROP TABLE IF EXISTS tmp_rotacion;

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE EXCEPTION 'Permiso insuficiente para generar el reporte: %', SQLERRM;
        WHEN OTHERS THEN
            RAISE EXCEPTION 'Error inesperado en sp_reporte_rotacion_inventario: % (SQLSTATE %)',
                SQLERRM, SQLSTATE;
    END;
END;
$$;

-- Analiticos: tambien el auditor (solo lectura)
REVOKE EXECUTE ON FUNCTION sp_reporte_rotacion_inventario(DATE, DATE, INTEGER) FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION sp_reporte_rotacion_inventario(DATE, DATE, INTEGER)
    TO db_admin, inventory_manager, auditor;
