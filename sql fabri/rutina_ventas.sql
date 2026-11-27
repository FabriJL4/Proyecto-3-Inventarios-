-- FASE 5 - RUTINA 1: PROCESAMIENTO DE VENTA Y DESPACHO
-- Requiere las tablas creadas en crearTablas.sql.
-- Ejemplo de entrada: '[{"sku":"ELE-101","cantidad":2},{"sku":"ELE-102","cantidad":1}]'::jsonb
-- La función NO hace COMMIT. Se debe invocar dentro de BEGIN/COMMIT o BEGIN/ROLLBACK.

CREATE OR REPLACE FUNCTION sp_procesar_venta(
    p_id_almacen INTEGER,
    p_productos JSONB
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_item RECORD;
    v_id_producto INTEGER;
    v_precio NUMERIC(12, 2);
    v_stock INTEGER;
    v_saldo INTEGER;
    v_id_venta INTEGER;
BEGIN
    -- 1. Validar los datos del pedido.
    IF p_id_almacen IS NULL OR NOT EXISTS (
        SELECT 1 FROM almacenes WHERE id_almacen = p_id_almacen
    ) THEN
        RAISE EXCEPTION 'El almacen indicado no existe o no esta disponible.';
    END IF;

    IF p_productos IS NULL OR jsonb_typeof(p_productos) <> 'array' THEN
        RAISE EXCEPTION 'El pedido debe ser una lista de productos.';
    END IF;

    IF jsonb_array_length(p_productos) = 0 THEN
        RAISE EXCEPTION 'El pedido debe contener al menos un producto.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM jsonb_to_recordset(p_productos) AS x(sku TEXT, cantidad INTEGER)
        WHERE x.sku IS NULL OR btrim(x.sku) = ''
           OR x.cantidad IS NULL OR x.cantidad <= 0
    ) THEN
        RAISE EXCEPTION 'Todos los productos deben tener un SKU y una cantidad mayor que cero.';
    END IF;

    IF (
        SELECT COUNT(*) <> COUNT(DISTINCT x.sku)
        FROM jsonb_to_recordset(p_productos) AS x(sku TEXT, cantidad INTEGER)
    ) THEN
        RAISE EXCEPTION 'No repita el mismo SKU en un pedido.';
    END IF;

    -- 2. Verificar todas las existencias ANTES de crear la venta.
    -- FOR UPDATE bloquea las filas de stock durante esta transaccion.
    FOR v_item IN
        SELECT x.sku, x.cantidad
        FROM jsonb_to_recordset(p_productos) AS x(sku TEXT, cantidad INTEGER)
        ORDER BY x.sku
    LOOP
        SELECT p.id_producto, p.precio_venta, e.stock_actual
          INTO v_id_producto, v_precio, v_stock
        FROM productos p
        JOIN existencias e ON e.id_producto = p.id_producto
        WHERE p.sku = v_item.sku
          AND e.id_almacen = p_id_almacen
        FOR UPDATE OF e;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'El producto % no esta disponible en el almacen % o no tiene acceso.',
                v_item.sku, p_id_almacen;
        END IF;

        IF v_stock < v_item.cantidad THEN
            RAISE EXCEPTION 'Stock insuficiente para %. Disponible: %, solicitado: %.',
                v_item.sku, v_stock, v_item.cantidad;
        END IF;
    END LOOP;

    -- 3. Registrar la cabecera de la venta.
    INSERT INTO ventas (id_almacen)
    VALUES (p_id_almacen)
    RETURNING id_venta INTO v_id_venta;

    -- 4. Guardar el detalle, descontar stock y registrar los movimientos.
    FOR v_item IN
        SELECT x.sku, x.cantidad
        FROM jsonb_to_recordset(p_productos) AS x(sku TEXT, cantidad INTEGER)
        ORDER BY x.sku
    LOOP
        SELECT id_producto, precio_venta
          INTO v_id_producto, v_precio
        FROM productos
        WHERE sku = v_item.sku;

        INSERT INTO detalle_venta (id_venta, id_producto, cantidad, precio_unitario)
        VALUES (v_id_venta, v_id_producto, v_item.cantidad, v_precio);

        UPDATE existencias
        SET stock_actual = stock_actual - v_item.cantidad
        WHERE id_producto = v_id_producto AND id_almacen = p_id_almacen
        RETURNING stock_actual INTO v_saldo;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'No se pudo actualizar el stock del producto %.', v_item.sku;
        END IF;

        INSERT INTO movimientos_inventario (
            id_producto, id_almacen, tipo_movimiento, cantidad,
            saldo_posterior, valor_unitario
        ) VALUES (
            v_id_producto, p_id_almacen, 'SALIDA', v_item.cantidad,
            v_saldo, v_precio
        );
    END LOOP;

    RETURN v_id_venta;
END;
$$;
