-- FASE 5 - RUTINA 2: TRANSFERENCIA ENTRE ALMACENES
-- PostgreSQL / PL/pgSQL
-- Basada en las tablas de crearTablas.sql de Petit Monde.
-- No ejecuta COMMIT ni ROLLBACK internamente: la llamada debe hacerse
-- dentro de una transaccion manejada con BEGIN y COMMIT o ROLLBACK.
-- SECURITY INVOKER: respeta los permisos y las politicas RLS del usuario.

CREATE OR REPLACE FUNCTION sp_transferir_inventario(
    p_id_producto INTEGER,
    p_id_almacen_origen INTEGER,
    p_id_almacen_destino INTEGER,
    p_cantidad INTEGER
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_stock_origen INTEGER;
    v_stock_destino INTEGER;
    v_id_transferencia INTEGER;
    v_costo NUMERIC(12,2);
BEGIN
    -- 1. Revisar los parametros de entrada.
    IF p_id_producto IS NULL OR p_id_almacen_origen IS NULL
       OR p_id_almacen_destino IS NULL OR p_cantidad IS NULL THEN
        RAISE EXCEPTION 'Debe indicar producto, almacen origen, almacen destino y cantidad.';
    END IF;

    IF p_cantidad <= 0 THEN
        RAISE EXCEPTION 'La cantidad a transferir debe ser mayor que cero.';
    END IF;

    IF p_id_almacen_origen = p_id_almacen_destino THEN
        RAISE EXCEPTION 'El almacen de origen y el de destino deben ser distintos.';
    END IF;

    SELECT costo_unitario INTO v_costo
    FROM productos WHERE id_producto = p_id_producto;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El producto % no existe o no esta disponible.', p_id_producto;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM almacenes WHERE id_almacen = p_id_almacen_origen)
       OR NOT EXISTS (SELECT 1 FROM almacenes WHERE id_almacen = p_id_almacen_destino) THEN
        RAISE EXCEPTION 'Uno de los almacenes indicados no existe o no esta disponible.';
    END IF;

    -- 2. Bloquear las filas existentes del producto en ambos almacenes.
    -- Se toman en orden para reducir conflictos entre transferencias simultaneas.
    PERFORM 1
    FROM existencias
    WHERE id_producto = p_id_producto
      AND id_almacen IN (p_id_almacen_origen, p_id_almacen_destino)
    ORDER BY id_almacen
    FOR UPDATE;

    -- Comprobar las existencias del origen antes de registrar movimientos.
    SELECT stock_actual INTO v_stock_origen
    FROM existencias
    WHERE id_producto = p_id_producto
      AND id_almacen = p_id_almacen_origen;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El producto % no tiene existencias accesibles en el almacen de origen %.',
            p_id_producto, p_id_almacen_origen;
    END IF;

    IF v_stock_origen < p_cantidad THEN
        RAISE EXCEPTION 'Stock insuficiente en almacen %. Disponible: %, solicitado: %.',
            p_id_almacen_origen, v_stock_origen, p_cantidad;
    END IF;

    -- 3. Registrar la transferencia y el usuario que la realiza.
    INSERT INTO transferencias (
        id_producto, id_almacen_origen, id_almacen_destino,
        cantidad, usuario_responsable
    ) VALUES (
        p_id_producto, p_id_almacen_origen, p_id_almacen_destino,
        p_cantidad, CURRENT_USER
    )
    RETURNING id_transferencia INTO v_id_transferencia;

    -- 4. Restar del origen. La condicion adicional evita stock negativo.
    UPDATE existencias
    SET stock_actual = stock_actual - p_cantidad
    WHERE id_producto = p_id_producto
      AND id_almacen = p_id_almacen_origen
      AND stock_actual >= p_cantidad
    RETURNING stock_actual INTO v_stock_origen;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No se pudo descontar el inventario del almacen de origen %.',
            p_id_almacen_origen;
    END IF;

    -- 5. Sumar en destino. Si alli no existia el producto, crear su registro.
    INSERT INTO existencias (id_producto, id_almacen, stock_actual)
    VALUES (p_id_producto, p_id_almacen_destino, p_cantidad)
    ON CONFLICT (id_producto, id_almacen)
    DO UPDATE SET stock_actual = existencias.stock_actual + EXCLUDED.stock_actual
    RETURNING stock_actual INTO v_stock_destino;

    -- 6. Guardar la salida y la entrada en la bitacora.
    INSERT INTO movimientos_inventario (
        id_producto, id_almacen, tipo_movimiento, cantidad,
        saldo_posterior, valor_unitario
    ) VALUES
    (p_id_producto, p_id_almacen_origen, 'SALIDA', p_cantidad,
        v_stock_origen, v_costo),
    (p_id_producto, p_id_almacen_destino, 'ENTRADA', p_cantidad,
        v_stock_destino, v_costo);

    RETURN v_id_transferencia;
END;
$$;
