-- Proyecto III - Sistema de Gestión de Inventarios Petit Monde
-- TI-3600 Bases de Datos | PostgreSQL
-- Ejecutar una sola vez como superusuario en una base de datos de prueba vacía.
-- Revisar los mensajes de las 15 pruebas en orden; las pruebas 5 y 9 conservan cambios.
-- Los roles son globales al servidor; utilizar un entorno de pruebas.

BEGIN;
SET LOCAL search_path TO public;
-- Evitar instalar sobre una base que ya contiene objetos de trabajo.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = current_user AND rolsuper) THEN
        RAISE EXCEPTION 'Ejecute la instalacion como superusuario de PostgreSQL.';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
               WHERE n.nspname='public' AND c.relkind IN ('r','p','v','m','S','f'))
       OR EXISTS (SELECT 1 FROM pg_proc f JOIN pg_namespace n ON n.oid=f.pronamespace
                  WHERE n.nspname='public') THEN
        RAISE EXCEPTION 'La instalacion requiere una base vacia (esquema public). No se modificaran objetos existentes.';
    END IF;
END $$;

-- FASE 1. ESQUEMA NORMALIZADO - DDL
CREATE TABLE categorias (
    id_categoria INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre TEXT NOT NULL UNIQUE
);

CREATE TABLE subcategorias (
    id_subcategoria INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_categoria INTEGER NOT NULL REFERENCES categorias (id_categoria),
    nombre TEXT NOT NULL,
    UNIQUE (id_categoria, nombre)
);

CREATE TABLE proveedores (
    id_proveedor INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre TEXT NOT NULL,
    contacto_principal TEXT NOT NULL,
    telefono TEXT NOT NULL,
    pais TEXT NOT NULL
);

CREATE TABLE almacenes (
    id_almacen INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre TEXT NOT NULL,
    ubicacion TEXT NOT NULL
);

CREATE TABLE productos (
    id_producto INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sku TEXT NOT NULL UNIQUE,
    nombre TEXT NOT NULL,
    id_subcategoria INTEGER NOT NULL REFERENCES subcategorias (id_subcategoria),
    id_proveedor INTEGER NOT NULL REFERENCES proveedores (id_proveedor),
    costo_unitario NUMERIC(12, 2) NOT NULL CHECK (costo_unitario >= 0),
    precio_venta NUMERIC(12, 2) NOT NULL CHECK (precio_venta >= 0)
);

--  crear las tablas de existencias y movimientos
CREATE TABLE existencias (
    id_producto INTEGER NOT NULL REFERENCES productos (id_producto),
    id_almacen INTEGER NOT NULL REFERENCES almacenes (id_almacen),
    stock_actual INTEGER NOT NULL DEFAULT 0 CHECK (stock_actual >= 0),
    stock_minimo INTEGER NOT NULL DEFAULT 0 CHECK (stock_minimo >= 0),
    stock_optimo INTEGER NOT NULL DEFAULT 0 CHECK (stock_optimo >= stock_minimo),
    unidades_pendientes INTEGER NOT NULL DEFAULT 0 CHECK (unidades_pendientes >= 0),
    pasillo TEXT,
    estante TEXT,
    PRIMARY KEY (id_producto, id_almacen)
);

CREATE TABLE movimientos_inventario (
    id_movimiento INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_producto INTEGER NOT NULL,
    id_almacen INTEGER NOT NULL,
    fecha_movimiento TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    tipo_movimiento TEXT NOT NULL CHECK (tipo_movimiento IN ('ENTRADA', 'SALIDA')),
    cantidad INTEGER NOT NULL CHECK (cantidad > 0),
    saldo_posterior INTEGER CHECK (saldo_posterior >= 0),
    valor_unitario NUMERIC(12, 2) CHECK (valor_unitario >= 0),
    FOREIGN KEY (id_producto, id_almacen)
        REFERENCES existencias (id_producto, id_almacen)
);

-- crear las tablas de ventas y transferencias
CREATE TABLE ventas (
    id_venta INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_almacen INTEGER NOT NULL REFERENCES almacenes (id_almacen),
    fecha_venta TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE detalle_venta (
    id_venta INTEGER NOT NULL REFERENCES ventas (id_venta),
    id_producto INTEGER NOT NULL REFERENCES productos (id_producto),
    cantidad INTEGER NOT NULL CHECK (cantidad > 0),
    precio_unitario NUMERIC(12, 2) NOT NULL CHECK (precio_unitario >= 0),
    PRIMARY KEY (id_venta, id_producto)
);

CREATE TABLE transferencias (
    id_transferencia INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_producto INTEGER NOT NULL REFERENCES productos (id_producto),
    id_almacen_origen INTEGER NOT NULL REFERENCES almacenes (id_almacen),
    id_almacen_destino INTEGER NOT NULL REFERENCES almacenes (id_almacen),
    cantidad INTEGER NOT NULL CHECK (cantidad > 0),
    fecha_transferencia TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    usuario_responsable TEXT NOT NULL,
    CHECK (id_almacen_origen <> id_almacen_destino)
);

-- FASE 1. DATOS DEL ANEXO 1 - DML
-- insertar los datos de catalogo del anexo 1
INSERT INTO categorias (nombre)
VALUES
    ('Muebles'),
    ('Electrónica'),
    ('Accesorios');

INSERT INTO subcategorias (id_categoria, nombre)
SELECT c.id_categoria, datos.subcategoria
FROM (
    VALUES
        ('Electrónica', 'Monitores'),
        ('Electrónica', 'Periféricos'),
        ('Muebles', 'Oficina'),
        ('Accesorios', 'Periféricos'),
        ('Accesorios', 'Cables')
) AS datos (categoria, subcategoria)
JOIN categorias AS c ON c.nombre = datos.categoria;

INSERT INTO proveedores (nombre, contacto_principal, telefono, pais)
VALUES
    ('Tech Supplies Co.', 'Carlos Ruiz', '+506 8888-1111', 'Costa Rica'),
    ('Muebles & Confort', 'Ana Gómez', '+506 8888-2222', 'Costa Rica'),
    ('Importadora Global', 'Luis Mora', '+506 8888-3333', 'Costa Rica');

INSERT INTO almacenes (nombre, ubicacion)
VALUES
    ('Almacén Central', 'Cartago, Costa Rica'),
    ('Bodega Norte', 'San José, Costa Rica');

-- insertar los productos del anexo 1
INSERT INTO productos (
    sku, nombre, id_subcategoria, id_proveedor, costo_unitario, precio_venta
)
SELECT
    datos.sku,
    datos.producto,
    s.id_subcategoria,
    p.id_proveedor,
    datos.costo_unitario,
    datos.precio_venta
FROM (
    VALUES
        ('ELE-101', 'Monitor Gamer 27" 144Hz', 'Electrónica', 'Monitores',
         'Tech Supplies Co.', 180.00, 280.00),
        ('ELE-102', 'Teclado Mecánico RGB', 'Electrónica', 'Periféricos',
         'Tech Supplies Co.', 35.00, 65.00),
        ('OFF-201', 'Silla Ergonómica Ejecutiva', 'Muebles', 'Oficina',
         'Muebles & Confort', 110.00, 195.00),
        ('OFF-202', 'Escritorio Ajustable de Pie', 'Muebles', 'Oficina',
         'Muebles & Confort', 210.00, 350.00),
        ('ACC-301', 'Mousepad XL Antideslizante', 'Accesorios', 'Periféricos',
         'Importadora Global', 6.50, 15.00),
        ('ACC-302', 'Cable HDMI 2.1 2m', 'Accesorios', 'Cables',
         'Importadora Global', 3.00, 8.00)
) AS datos (
    sku, producto, categoria, subcategoria, proveedor, costo_unitario, precio_venta
)
JOIN categorias AS c ON c.nombre = datos.categoria
JOIN subcategorias AS s
    ON s.id_categoria = c.id_categoria
   AND s.nombre = datos.subcategoria
JOIN proveedores AS p ON p.nombre = datos.proveedor
RETURNING sku, nombre;

-- insertar las existencias del anexo 1
-- Datos de prueba: stock optimo = doble del minimo, unidades pendientes = 0
INSERT INTO existencias (
    id_producto, id_almacen, stock_actual, stock_minimo,
    stock_optimo, unidades_pendientes, pasillo, estante
)
SELECT
    p.id_producto,
    a.id_almacen,
    datos.stock_actual,
    datos.stock_minimo,
    datos.stock_minimo * 2,
    0,
    datos.pasillo,
    datos.estante
FROM (
    VALUES
        ('ELE-101', 'Almacén Central', 15,  5, 'A', '01'),
        ('ELE-102', 'Almacén Central',  4, 10, 'A', '02'),
        ('OFF-201', 'Almacén Central',  8,  3, 'B', '05'),
        ('OFF-202', 'Almacén Central',  0,  2, 'B', '06'),
        ('ACC-301', 'Bodega Norte',    45, 15, 'C', '01'),
        ('ACC-302', 'Bodega Norte',     8, 12, 'C', '03')
) AS datos (sku, almacen, stock_actual, stock_minimo, pasillo, estante)
JOIN productos AS p ON p.sku = datos.sku
JOIN almacenes AS a ON a.nombre = datos.almacen
RETURNING id_producto, id_almacen, stock_actual, stock_minimo;

-- registrar las ultimas entradas del anexo 1
INSERT INTO movimientos_inventario (
    id_producto, id_almacen, fecha_movimiento, tipo_movimiento, cantidad
)
SELECT
    p.id_producto,
    a.id_almacen,
    datos.fecha_entrada,
    'ENTRADA',
    datos.cantidad
FROM (
    VALUES
        ('ELE-101', 'Almacén Central', DATE '2026-10-15', 10),
        ('ELE-102', 'Almacén Central', DATE '2026-09-20', 20),
        ('OFF-201', 'Almacén Central', DATE '2026-10-01',  5),
        ('OFF-202', 'Almacén Central', DATE '2026-08-10',  2),
        ('ACC-301', 'Bodega Norte',    DATE '2026-10-18', 50),
        ('ACC-302', 'Bodega Norte',    DATE '2026-09-05', 30)
) AS datos (sku, almacen, fecha_entrada, cantidad)
JOIN productos AS p ON p.sku = datos.sku
JOIN almacenes AS a ON a.nombre = datos.almacen
RETURNING id_producto, id_almacen, fecha_movimiento, tipo_movimiento, cantidad;

-- Datos históricos de enero a marzo de 2026 para los reportes.
-- Las salidas se valoran al precio de venta y las entradas al costo.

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

-- FASE 2. CONTROL DE ACCESO RBAC
-- crear los roles de seguridad
DO $$
DECLARE
    v_rol text;
BEGIN
    FOREACH v_rol IN ARRAY ARRAY['db_admin','inventory_manager','auditor'] LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname=v_rol) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN', v_rol);
        ELSIF EXISTS (SELECT 1 FROM pg_roles WHERE rolname=v_rol
                      AND (rolsuper OR rolcanlogin OR rolbypassrls OR rolreplication
                           OR rolcreatedb OR (rolcreaterole AND v_rol <> 'db_admin')))
              OR EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid=m.member
                         WHERE r.rolname=v_rol) THEN
            RAISE EXCEPTION 'Rol existente % incompatible con el perfil de prueba. Use un servidor aislado.', v_rol;
        END IF;
    END LOOP;
END $$;

-- configurar acceso a la base de datos
DO $$
BEGIN
    EXECUTE format('GRANT CONNECT, TEMPORARY ON DATABASE %I TO db_admin, inventory_manager, auditor', current_database());
END $$;

GRANT USAGE ON SCHEMA public
TO db_admin, inventory_manager, auditor;

GRANT CREATE ON SCHEMA public
TO db_admin;

-- asignar permisos sobre las tablas

-- administrador: control de las tablas y secuencias
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO db_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO db_admin;

-- gestor: consultar catalogos
GRANT SELECT ON categorias, subcategorias, proveedores, almacenes
TO inventory_manager;

-- gestor: consultar y modificar productos y existencias
GRANT SELECT, INSERT, UPDATE ON productos, existencias
TO inventory_manager;

-- gestor: registrar operaciones de inventario
GRANT SELECT, INSERT ON movimientos_inventario, ventas,
detalle_venta, transferencias
TO inventory_manager;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public
TO inventory_manager;

-- auditor: consultar productos, almacenes y movimientos
GRANT SELECT ON productos, almacenes, movimientos_inventario
TO auditor;

-- restringir el acceso general a la base de datos
DO $$
BEGIN
    EXECUTE format('REVOKE CONNECT ON DATABASE %I FROM PUBLIC', current_database());
END $$;

-- impedir la creacion de objetos sin autorizacion
REVOKE CREATE ON SCHEMA public FROM PUBLIC;

-- eliminar permisos generales sobre las tablas
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM PUBLIC;

-- verificar los permisos asignados a cada rol
SELECT
    rol,
    tabla,
    permiso,
    has_table_privilege(rol, tabla, permiso) AS permitido
FROM (
    VALUES
        ('db_admin', 'productos', 'SELECT'),
        ('db_admin', 'existencias', 'DELETE'),
        ('inventory_manager', 'productos', 'INSERT'),
        ('inventory_manager', 'productos', 'DELETE'),
        ('inventory_manager', 'categorias', 'SELECT'),
        ('auditor', 'movimientos_inventario', 'SELECT'),
        ('auditor', 'productos', 'INSERT')
) AS pruebas(rol, tabla, permiso);

-- permitir que el administrador gestione roles
ALTER ROLE db_admin CREATEROLE;

-- asignar la administracion de las tablas a db_admin
ALTER TABLE almacenes OWNER TO db_admin;
ALTER TABLE categorias OWNER TO db_admin;
ALTER TABLE detalle_venta OWNER TO db_admin;
ALTER TABLE existencias OWNER TO db_admin;
ALTER TABLE movimientos_inventario OWNER TO db_admin;
ALTER TABLE productos OWNER TO db_admin;
ALTER TABLE proveedores OWNER TO db_admin;
ALTER TABLE subcategorias OWNER TO db_admin;
ALTER TABLE transferencias OWNER TO db_admin;
ALTER TABLE ventas OWNER TO db_admin;

-- FASE 3. Seguridad a nivel de fila (RLS)
-- app.almacenes simula la asignación de almacenes y es modificable por el usuario.
-- El gestor accede a los almacenes declarados; el auditor tiene lectura.
-- El administrador, como propietario, no está sujeto a las políticas actuales.
-- 1. Funcion de contexto: devuelve los almacenes de la sesion como arreglo
CREATE OR REPLACE FUNCTION fn_almacenes_asignados()
RETURNS INTEGER[]
LANGUAGE sql
STABLE
SECURITY INVOKER
AS $$
    SELECT string_to_array(
               NULLIF(btrim(current_setting('app.almacenes', true)), ''),
               ','
           )::INTEGER[];
$$;

-- 2. Activar RLS en las tablas operativas
ALTER TABLE existencias            ENABLE ROW LEVEL SECURITY;
ALTER TABLE movimientos_inventario ENABLE ROW LEVEL SECURITY;
ALTER TABLE ventas                 ENABLE ROW LEVEL SECURITY;
ALTER TABLE detalle_venta          ENABLE ROW LEVEL SECURITY;
ALTER TABLE transferencias         ENABLE ROW LEVEL SECURITY;

-- 3. Politicas del gestor de inventario
CREATE POLICY pol_existencias_gestor ON existencias
    FOR ALL TO inventory_manager
    USING      (id_almacen = ANY (fn_almacenes_asignados()))
    WITH CHECK (id_almacen = ANY (fn_almacenes_asignados()));

CREATE POLICY pol_movimientos_gestor ON movimientos_inventario
    FOR ALL TO inventory_manager
    USING      (id_almacen = ANY (fn_almacenes_asignados()))
    WITH CHECK (id_almacen = ANY (fn_almacenes_asignados()));

CREATE POLICY pol_ventas_gestor ON ventas
    FOR ALL TO inventory_manager
    USING      (id_almacen = ANY (fn_almacenes_asignados()))
    WITH CHECK (id_almacen = ANY (fn_almacenes_asignados()));

-- El detalle no tiene almacen propio: hereda la visibilidad de su venta
CREATE POLICY pol_detalle_venta_gestor ON detalle_venta
    FOR ALL TO inventory_manager
    USING      (EXISTS (SELECT 1 FROM ventas v WHERE v.id_venta = detalle_venta.id_venta))
    WITH CHECK (EXISTS (SELECT 1 FROM ventas v WHERE v.id_venta = detalle_venta.id_venta));

-- Para consultar un traslado basta acceder a un almacén; para crearlo se requieren ambos.
CREATE POLICY pol_transferencias_gestor ON transferencias
    FOR ALL TO inventory_manager
    USING      (id_almacen_origen  = ANY (fn_almacenes_asignados())
             OR id_almacen_destino = ANY (fn_almacenes_asignados()))
    WITH CHECK (id_almacen_origen  = ANY (fn_almacenes_asignados())
            AND id_almacen_destino = ANY (fn_almacenes_asignados()));

-- 4. Politicas del auditor (solo lectura)
CREATE POLICY pol_existencias_auditor ON existencias
    FOR SELECT TO auditor
    USING (fn_almacenes_asignados() IS NULL
        OR id_almacen = ANY (fn_almacenes_asignados()));

CREATE POLICY pol_movimientos_auditor ON movimientos_inventario
    FOR SELECT TO auditor
    USING (fn_almacenes_asignados() IS NULL
        OR id_almacen = ANY (fn_almacenes_asignados()));

-- 5. Verificar las politicas creadas
SELECT tablename, policyname, roles, cmd
FROM pg_policies
WHERE schemaname = 'public'
ORDER BY tablename, policyname;

-- FASE 4. Reportería
-- SECURITY INVOKER aplica los permisos y las políticas RLS del usuario.

-- Indice para que el filtro por rango de fechas no recorra toda la tabla
CREATE INDEX IF NOT EXISTS ix_mov_fecha_producto
    ON movimientos_inventario (fecha_movimiento, id_producto);

-- Permisos de lectura del auditor para el reporte de rotación.
GRANT SELECT ON categorias, subcategorias, existencias TO auditor;

-- REPORTE 1: Valoracion de inventario y reabastecimiento
-- sp_reporte_valoracion_reabastecimiento(almacen, margen)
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
    -- Validar los parámetros del reporte.
    v_margen := COALESCE(p_margen_alerta, 0);

    IF v_margen < 0 THEN
        RAISE EXCEPTION 'El margen de alerta (%) no puede ser negativo. Operación cancelada.', v_margen;
    END IF;

    IF p_id_almacen IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM almacenes a WHERE a.id_almacen = p_id_almacen) THEN
        RAISE EXCEPTION 'El almacén % no existe. Operación cancelada.', p_id_almacen;
    END IF;

    -- Preparar la tabla temporal para los cálculos del reporte.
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

-- REPORTE 2: Rotacion de inventario en un rango de fechas
-- sp_reporte_rotacion_inventario(fecha_inicio, fecha_fin, categoria)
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
    indice_rotacion          NUMERIC,
    clasificacion_abc        TEXT
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
#variable_conflict use_column
DECLARE v_dias INTEGER;
BEGIN
    IF p_fecha_inicio > p_fecha_fin THEN
        RAISE EXCEPTION 'La fecha de inicio (%) no puede ser posterior a la fecha fin (%). Operación cancelada.',
            to_char(p_fecha_inicio, 'YYYY-MM-DD'), to_char(p_fecha_fin, 'YYYY-MM-DD')
            USING ERRCODE = '22007';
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
            -- Promedio estimado de saldos registrados; no ponderado por tiempo.
            -- Si no hay saldos históricos, se utiliza el stock actual.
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

        -- Calcular salidas diarias y días restantes; 9999 indica ausencia de salidas.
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

        RETURN QUERY
        SELECT t.sku, t.producto, t.categoria, t.stock_promedio,
               t.total_salidas_unidades, t.valor_total_salidas_usd,
               ROUND(t.promedio_diario_salidas, 2)::NUMERIC(10,2),
               t.dias_inventario_restante,
               -- Índice de rotación: salidas / stock promedio; NULL si no es calculable.
               CASE WHEN t.total_salidas_unidades = 0 THEN 0::NUMERIC
                    ELSE ROUND(t.total_salidas_unidades::NUMERIC / NULLIF(t.stock_promedio, 0), 2)
               END,
               t.clasificacion_abc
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

-- FASE 5. Gestión de transacciones
-- Las funciones respetan RBAC y RLS (SECURITY INVOKER).
-- BEGIN, COMMIT y ROLLBACK se controlan desde la transacción externa.
-- Las restricciones, los bloqueos y las excepciones preservan la integridad (ACID).

-- Rutina 1. Procesamiento de ventas y despacho de inventario.
-- Recibe el almacén y un arreglo JSONB de productos (SKU y cantidad).
-- Devuelve el ID de la venta.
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

    -- Validar que el pedido sea un arreglo JSONB.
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

    -- Evitar SKU repetidos por la clave primaria del detalle de venta.
    IF (
        SELECT COUNT(*) <> COUNT(DISTINCT x.sku)
        FROM jsonb_to_recordset(p_productos) AS x(sku TEXT, cantidad INTEGER)
    ) THEN
        RAISE EXCEPTION 'No repita el mismo SKU en un pedido.';
    END IF;

    -- Validar el stock antes de registrar la venta.
    -- FOR UPDATE bloquea las existencias visibles por RLS; el orden por SKU reduce conflictos.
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

    -- Registrar la cabecera y obtener el ID de la venta.
    INSERT INTO ventas (id_almacen)
    VALUES (p_id_almacen)
    RETURNING id_venta INTO v_id_venta;

    -- Registrar el detalle, descontar existencias y guardar los movimientos de salida.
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

    -- Devolver el ID de la venta; la confirmación depende del COMMIT externo.
    RETURN v_id_venta;
END;
$$;

-- Rutina 2. Transferencia de inventario entre almacenes.
-- Recibe producto, almacén de origen, almacén de destino y cantidad.
-- Devuelve el ID de la transferencia. RLS exige al gestor acceso a ambos almacenes.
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
    -- Validar parámetros, cantidades y almacenes distintos.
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

    -- Bloquear las existencias en orden de almacén para reducir conflictos concurrentes.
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

    -- Registrar el traslado y el rol responsable; RLS valida origen y destino.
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

    -- Sumar en destino o crear la existencia si aún no hay un registro.
    INSERT INTO existencias (id_producto, id_almacen, stock_actual)
    VALUES (p_id_producto, p_id_almacen_destino, p_cantidad)
    ON CONFLICT (id_producto, id_almacen)
    DO UPDATE SET stock_actual = existencias.stock_actual + EXCLUDED.stock_actual
    RETURNING stock_actual INTO v_stock_destino;

    -- Registrar la salida y la entrada al costo unitario, con sus saldos finales.
    INSERT INTO movimientos_inventario (
        id_producto, id_almacen, tipo_movimiento, cantidad,
        saldo_posterior, valor_unitario
    ) VALUES
    (p_id_producto, p_id_almacen_origen, 'SALIDA', p_cantidad,
        v_stock_origen, v_costo),
    (p_id_producto, p_id_almacen_destino, 'ENTRADA', p_cantidad,
        v_stock_destino, v_costo);

    -- Entregar el ID de la transferencia al usuario que ejecutó la rutina.
    RETURN v_id_transferencia;
END;
$$;

-- Permitir la ejecución de las rutinas solo al administrador y al gestor.
REVOKE ALL ON FUNCTION public.sp_procesar_venta(integer, jsonb)
FROM PUBLIC, auditor;
REVOKE ALL ON FUNCTION public.sp_transferir_inventario(integer, integer, integer, integer)
FROM PUBLIC, auditor;
GRANT EXECUTE ON FUNCTION public.sp_procesar_venta(integer, jsonb)
TO db_admin, inventory_manager;
GRANT EXECUTE ON FUNCTION public.sp_transferir_inventario(integer, integer, integer, integer)
TO db_admin, inventory_manager;

-- Verificacion de RBAC (no modifica datos).
SELECT rolname AS rol,
       has_function_privilege(rolname, 'public.sp_procesar_venta(integer,jsonb)', 'EXECUTE') AS permiso_ventas,
       has_function_privilege(rolname, 'public.sp_transferir_inventario(integer,integer,integer,integer)', 'EXECUTE') AS permiso_transferencias
FROM pg_roles
WHERE rolname IN ('db_admin', 'inventory_manager', 'auditor')
ORDER BY rolname;

COMMIT;

-- Fin de instalacion. Ejecutar las pruebas en orden numerico.

-- PRUEBAS FUNCIONALES 1 A 15
-- PRUEBA 1. Privilegios administrativos y acceso gerencial (db_admin).
BEGIN;
SET LOCAL ROLE db_admin;
SET LOCAL search_path TO public;
DO $$
DECLARE v_filas integer;
BEGIN
    RAISE NOTICE 'Prueba 1 - Creacion de tabla y rol. Rol: %', CURRENT_USER;
    CREATE TABLE public.prueba_admin_rbac (id INTEGER);
    CREATE ROLE prueba_admin_temporal NOLOGIN;
    RAISE NOTICE 'Prueba 1 - Ejecucion del reporte gerencial. Rol: %', CURRENT_USER;
    SELECT count(*) INTO v_filas FROM sp_reporte_valoracion_reabastecimiento(1, 10.0);
    IF v_filas <> 4 THEN RAISE EXCEPTION 'Prueba 1 fallida: reporte devolvio % filas', v_filas; END IF;
    RAISE NOTICE 'Prueba 1 correcta: tabla y rol creados; reporte con % filas. Se revierten los objetos temporales.', v_filas;
END $$;
ROLLBACK;

-- PRUEBA 2. Gestor sin permiso de crear roles (inventory_manager).
BEGIN;
SET LOCAL ROLE inventory_manager;
SET LOCAL search_path TO public;
DO $$
BEGIN
    RAISE NOTICE 'Prueba 2 - Restriccion administrativa. Rol: %', CURRENT_USER;
    BEGIN
        EXECUTE 'CREATE ROLE prueba_temporal_rbac NOLOGIN';
        RAISE EXCEPTION 'Prueba 2 fallida: el gestor pudo crear un rol';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'Acceso denegado correctamente: %', SQLERRM;
    END;
    RAISE NOTICE 'Prueba 2 correcta: el gestor no puede crear roles.';
END $$;
ROLLBACK;

-- PRUEBA 3. Venta con stock insuficiente (db_admin).
-- Solicitar 2 monitores y 100 teclados; se espera un rechazo sin cambios (15 y 4 unidades).
BEGIN;
SET LOCAL ROLE db_admin;
SET LOCAL search_path TO public;
DO $$
DECLARE
    v_monitor integer;
    v_teclado integer;
    v_ventas bigint;
    v_detalles bigint;
    v_movimientos bigint;
BEGIN
    SELECT e.stock_actual INTO STRICT v_monitor FROM existencias e
    JOIN productos p ON p.id_producto = e.id_producto
    WHERE p.sku = 'ELE-101' AND e.id_almacen = 1;
    SELECT e.stock_actual INTO STRICT v_teclado FROM existencias e
    JOIN productos p ON p.id_producto = e.id_producto
    WHERE p.sku = 'ELE-102' AND e.id_almacen = 1;
    IF v_monitor <> 15 OR v_teclado <> 4 THEN
        RAISE EXCEPTION 'Prueba 3 requiere los datos iniciales: 15 monitores y 4 teclados.';
    END IF;
    SELECT count(*) INTO v_ventas FROM ventas;
    SELECT count(*) INTO v_detalles FROM detalle_venta;
    SELECT count(*) INTO v_movimientos FROM movimientos_inventario;

    RAISE NOTICE 'Prueba 3 - Venta con stock insuficiente. Rol: %', CURRENT_USER;
    BEGIN
        PERFORM sp_procesar_venta(1,
            '[{"sku":"ELE-101","cantidad":2},{"sku":"ELE-102","cantidad":100}]'::jsonb);
        RAISE EXCEPTION 'Prueba 3 fallida: la venta fue permitida.';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Stock insuficiente para ELE-102. Disponible: 4, solicitado: 100.' THEN
            RAISE;
        END IF;
        RAISE NOTICE 'Error esperado: %', SQLERRM;
    END;

    IF (SELECT e.stock_actual FROM existencias e JOIN productos p USING (id_producto)
        WHERE p.sku = 'ELE-101' AND e.id_almacen = 1) IS DISTINCT FROM v_monitor
       OR (SELECT e.stock_actual FROM existencias e JOIN productos p USING (id_producto)
        WHERE p.sku = 'ELE-102' AND e.id_almacen = 1) IS DISTINCT FROM v_teclado
       OR (SELECT count(*) FROM ventas) <> v_ventas
       OR (SELECT count(*) FROM detalle_venta) <> v_detalles
       OR (SELECT count(*) FROM movimientos_inventario) <> v_movimientos THEN
        RAISE EXCEPTION 'Prueba 3 fallida: quedaron cambios parciales.';
    END IF;
    RAISE NOTICE 'Prueba 3 correcta: inventario y registros sin cambios.';
END $$;
ROLLBACK;
-- Verificar existencias despues del ROLLBACK (15 y 4).
SELECT p.sku, p.nombre, e.stock_actual
FROM public.existencias e JOIN public.productos p USING (id_producto)
WHERE p.sku IN ('ELE-101', 'ELE-102') AND e.id_almacen = 1
ORDER BY p.sku;

-- PRUEBA 4. Administrador ejecuta el reporte de valoracion (db_admin).
BEGIN;
SET LOCAL ROLE db_admin;
SET LOCAL search_path TO public;
DO $$
DECLARE r record; v_n integer := 0;
BEGIN
    RAISE NOTICE 'Prueba 4 - Reporte gerencial. Rol: %', CURRENT_USER;
    RAISE NOTICE 'sku | producto | stock | minimo | optimo | valor_inventario | valor_total_almacen | estado | a_pedir | costo_reposicion';
    FOR r IN SELECT * FROM sp_reporte_valoracion_reabastecimiento(1, 10.0) LOOP
        v_n := v_n + 1;
        IF r.almacen IS DISTINCT FROM 'Almacén Central' OR r.valor_total_almacen IS DISTINCT FROM 3720.00::numeric THEN
            RAISE EXCEPTION 'Prueba 4 fallida: almacen o valor total inesperado';
        END IF;
        RAISE NOTICE '% | % | % | % | % | % | % | % | % | %',
            r.sku, r.producto, r.stock_actual, r.stock_minimo, r.stock_optimo,
            r.valor_inventario, r.valor_total_almacen, r.estado, r.cantidad_a_pedir, r.costo_estimado_reposicion;
    END LOOP;
    IF v_n <> 4 THEN RAISE EXCEPTION 'Prueba 4 fallida: se esperaban cuatro productos'; END IF;
    RAISE NOTICE 'Prueba 4 correcta: cuatro productos, total USD 3720.00.';
END $$;
ROLLBACK;

-- PRUEBA 5. Transferencia exitosa (db_admin).
-- Trasladar 5 monitores de Central a Norte; saldos esperados: 10 y 5.
-- Verificar el registro y los dos movimientos antes de confirmar con COMMIT.
BEGIN;
SET LOCAL ROLE db_admin;
SET LOCAL search_path TO public;
DO $$
DECLARE
    v_producto integer;
    v_transferencia integer;
    v_fecha timestamp;
BEGIN
    SELECT id_producto INTO STRICT v_producto FROM productos WHERE sku = 'ELE-101';
    -- Evitar una segunda transferencia si ya se ejecuto esta prueba.
    IF (SELECT stock_actual FROM existencias WHERE id_producto = v_producto AND id_almacen = 1) IS DISTINCT FROM 15
       OR COALESCE((SELECT stock_actual FROM existencias WHERE id_producto = v_producto AND id_almacen = 2), 0) <> 0 THEN
        RAISE EXCEPTION 'Prueba 5 requiere 15 monitores en Central y 0 en Norte. No repetir en una base ya probada.';
    END IF;
    RAISE NOTICE 'Prueba 5 - Transferencia exitosa. Rol: %', CURRENT_USER;
    v_transferencia := sp_transferir_inventario(v_producto, 1, 2, 5);

    SELECT fecha_transferencia INTO STRICT v_fecha FROM transferencias
    WHERE id_transferencia = v_transferencia AND id_producto = v_producto
      AND id_almacen_origen = 1 AND id_almacen_destino = 2 AND cantidad = 5
      AND usuario_responsable = CURRENT_USER;

    IF (SELECT stock_actual FROM existencias WHERE id_producto = v_producto AND id_almacen = 1) IS DISTINCT FROM 10
       OR (SELECT stock_actual FROM existencias WHERE id_producto = v_producto AND id_almacen = 2) IS DISTINCT FROM 5
       OR (SELECT count(*) FROM movimientos_inventario WHERE id_producto = v_producto
           AND fecha_movimiento = v_fecha AND id_almacen = 1 AND tipo_movimiento = 'SALIDA'
           AND cantidad = 5 AND saldo_posterior = 10) <> 1
       OR (SELECT count(*) FROM movimientos_inventario WHERE id_producto = v_producto
           AND fecha_movimiento = v_fecha AND id_almacen = 2 AND tipo_movimiento = 'ENTRADA'
           AND cantidad = 5 AND saldo_posterior = 5) <> 1 THEN
        RAISE EXCEPTION 'Prueba 5 fallida: stock o movimientos incorrectos.';
    END IF;
    RAISE NOTICE 'Prueba 5 correcta: transferencia %, Central 10, Norte 5; dos movimientos registrados.', v_transferencia;
END $$;
COMMIT;
-- Verificar el traslado confirmado y correlacionar sus movimientos por fecha y producto.
WITH ultima AS (
    SELECT t.* FROM public.transferencias t
    JOIN public.productos p USING (id_producto)
    WHERE p.sku = 'ELE-101' AND t.id_almacen_origen = 1 AND t.id_almacen_destino = 2
    ORDER BY t.id_transferencia DESC LIMIT 1
)
SELECT t.id_transferencia, t.usuario_responsable, p.sku, a.nombre AS almacen,
       m.tipo_movimiento, m.cantidad, m.saldo_posterior, e.stock_actual
FROM ultima t
JOIN public.productos p USING (id_producto)
JOIN public.movimientos_inventario m ON m.id_producto = t.id_producto AND m.fecha_movimiento = t.fecha_transferencia
    AND m.id_almacen IN (t.id_almacen_origen, t.id_almacen_destino)
JOIN public.almacenes a ON a.id_almacen = m.id_almacen
JOIN public.existencias e ON e.id_producto = m.id_producto AND e.id_almacen = m.id_almacen
ORDER BY m.id_movimiento;

-- PRUEBA 6. Transferencia con stock insuficiente (db_admin).
-- Solicitar 5000 monitores; se espera un rechazo y saldos de 10 y 5 sin cambios.
BEGIN;
SET LOCAL ROLE db_admin;
SET LOCAL search_path TO public;
DO $$
DECLARE
    v_producto integer;
    v_origen integer;
    v_destino integer;
    v_transferencias bigint;
    v_movimientos bigint;
BEGIN
    SELECT id_producto INTO STRICT v_producto FROM productos WHERE sku = 'ELE-101';
    SELECT stock_actual INTO STRICT v_origen FROM existencias WHERE id_producto = v_producto AND id_almacen = 1;
    SELECT stock_actual INTO STRICT v_destino FROM existencias WHERE id_producto = v_producto AND id_almacen = 2;
    IF v_origen <> 10 OR v_destino <> 5 THEN
        RAISE EXCEPTION 'Prueba 6 requiere el resultado de la prueba 5: Central 10, Norte 5.';
    END IF;
    SELECT count(*) INTO v_transferencias FROM transferencias;
    SELECT count(*) INTO v_movimientos FROM movimientos_inventario;

    RAISE NOTICE 'Prueba 6 - Transferencia con stock insuficiente. Rol: %', CURRENT_USER;
    BEGIN
        PERFORM sp_transferir_inventario(v_producto, 1, 2, 5000);
        RAISE EXCEPTION 'Prueba 6 fallida: la transferencia fue permitida.';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Stock insuficiente en almacen 1. Disponible: 10, solicitado: 5000.' THEN
            RAISE;
        END IF;
        RAISE NOTICE 'Error esperado: %', SQLERRM;
    END;
    IF (SELECT stock_actual FROM existencias WHERE id_producto = v_producto AND id_almacen = 1) IS DISTINCT FROM v_origen
       OR (SELECT stock_actual FROM existencias WHERE id_producto = v_producto AND id_almacen = 2) IS DISTINCT FROM v_destino
       OR (SELECT count(*) FROM transferencias) <> v_transferencias
       OR (SELECT count(*) FROM movimientos_inventario) <> v_movimientos THEN
        RAISE EXCEPTION 'Prueba 6 fallida: quedaron cambios parciales.';
    END IF;
    RAISE NOTICE 'Prueba 6 correcta: inventario y registros sin cambios.';
END $$;
ROLLBACK;
-- Verificar existencias despues del ROLLBACK (10 y 5).
SELECT a.nombre AS almacen, e.stock_actual
FROM public.existencias e JOIN public.almacenes a USING (id_almacen)
JOIN public.productos p USING (id_producto)
WHERE p.sku = 'ELE-101' ORDER BY a.id_almacen;

-- PRUEBA 7. RLS filtra las existencias por almacen (inventory_manager).
BEGIN;
SET LOCAL ROLE inventory_manager;
SET LOCAL search_path TO public;
SELECT set_config('app.almacenes', '2', true);
DO $$
DECLARE r record; v_n integer := 0;
BEGIN
    RAISE NOTICE 'Prueba 7 - Gestor con contexto Almacen 2. Rol: %', CURRENT_USER;
    RAISE NOTICE 'id_almacen | almacen | sku | stock_actual';
    FOR r IN SELECT e.id_almacen, a.nombre AS almacen, p.sku, e.stock_actual
             FROM existencias e JOIN almacenes a USING (id_almacen)
             JOIN productos p USING (id_producto) ORDER BY e.id_almacen, p.sku LOOP
        v_n := v_n + 1;
        IF r.id_almacen <> 2 THEN RAISE EXCEPTION 'Prueba 7 fallida: fila fuera del contexto'; END IF;
        RAISE NOTICE '% | % | % | %', r.id_almacen, r.almacen, r.sku, r.stock_actual;
    END LOOP;
    -- Tras prueba 5: mousepad, cable y monitor en Norte.
    IF v_n <> 3 THEN RAISE EXCEPTION 'Prueba 7 fallida: se esperaban 3 filas en Norte, hay %', v_n; END IF;
    RAISE NOTICE 'Prueba 7 correcta: solo tres existencias de Bodega Norte.';
END $$;
ROLLBACK;

-- PRUEBA 8. Gestor no consulta ni modifica otro almacen (inventory_manager).
BEGIN;
SET LOCAL ROLE inventory_manager;
SET LOCAL search_path TO public;
SELECT set_config('app.almacenes', '2', true);
DO $$
DECLARE v_n integer; v_producto integer;
BEGIN
    RAISE NOTICE 'Prueba 8 - Gestor de Norte intenta acceder a Central. Rol: %', CURRENT_USER;
    SELECT count(*) INTO v_n FROM existencias WHERE id_almacen = 1;
    RAISE NOTICE 'Filas visibles de Central: % (esperado 0)', v_n;
    IF v_n <> 0 THEN RAISE EXCEPTION 'Prueba 8 fallida: lectura permitida'; END IF;
    UPDATE existencias SET stock_actual = 0 WHERE id_almacen = 1;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    RAISE NOTICE 'Filas modificadas de Central: % (esperado 0)', v_n;
    IF v_n <> 0 THEN RAISE EXCEPTION 'Prueba 8 fallida: actualizacion permitida'; END IF;
    SELECT id_producto INTO STRICT v_producto FROM productos WHERE sku='ACC-301';
    BEGIN
        INSERT INTO existencias (id_producto, id_almacen, stock_actual, stock_minimo, stock_optimo)
        VALUES (v_producto, 1, 10, 1, 2);
        RAISE EXCEPTION 'Prueba 8 fallida: insercion permitida';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'Insercion bloqueada correctamente: %', SQLERRM;
    END;
    RAISE NOTICE 'Prueba 8 correcta: lectura, actualizacion e insercion restringidas.';
END $$;
ROLLBACK;

-- PRUEBA 9. Venta en almacen autorizado (inventory_manager).
-- Vender 2 mousepads en el almacén autorizado (2); saldo esperado: 43.
-- Confirmar la venta, el detalle y el movimiento de salida con COMMIT.
BEGIN;
SET LOCAL ROLE inventory_manager;
SET LOCAL search_path TO public;
SELECT set_config('app.almacenes', '2', true);
DO $$
DECLARE
    v_producto integer;
    v_venta integer;
    v_fecha timestamp;
BEGIN
    SELECT id_producto INTO STRICT v_producto FROM productos WHERE sku = 'ACC-301';
    IF (SELECT stock_actual FROM existencias WHERE id_producto = v_producto AND id_almacen = 2) IS DISTINCT FROM 45 THEN
        RAISE EXCEPTION 'Prueba 9 requiere 45 mousepads en Norte. No repetir en una base ya probada.';
    END IF;
    IF EXISTS (SELECT 1 FROM existencias WHERE id_almacen <> 2) THEN
        RAISE EXCEPTION 'Prueba 9 fallida: RLS no esta restringiendo la visibilidad del gestor.';
    END IF;
    RAISE NOTICE 'Prueba 9 - Venta autorizada. Rol: %', CURRENT_USER;
    v_venta := sp_procesar_venta(2, '[{"sku":"ACC-301","cantidad":2}]'::jsonb);

    SELECT fecha_venta INTO STRICT v_fecha FROM ventas WHERE id_venta = v_venta AND id_almacen = 2;
    IF (SELECT stock_actual FROM existencias WHERE id_producto = v_producto AND id_almacen = 2) IS DISTINCT FROM 43
       OR NOT EXISTS (SELECT 1 FROM detalle_venta WHERE id_venta = v_venta AND id_producto = v_producto AND cantidad = 2 AND precio_unitario = 15.00)
       OR (SELECT count(*) FROM movimientos_inventario WHERE id_producto = v_producto AND id_almacen = 2
           AND fecha_movimiento = v_fecha AND tipo_movimiento = 'SALIDA' AND cantidad = 2 AND saldo_posterior = 43) <> 1 THEN
        RAISE EXCEPTION 'Prueba 9 fallida: stock, detalle o movimiento incorrecto.';
    END IF;
    RAISE NOTICE 'Prueba 9 correcta: venta %, 2 mousepads vendidos, saldo 43.', v_venta;
END $$;
COMMIT;
-- Verificacion posterior al COMMIT.
SELECT v.id_venta, a.nombre AS almacen, p.sku, d.cantidad AS cantidad_vendida,
       d.precio_unitario, m.tipo_movimiento, m.saldo_posterior, e.stock_actual
FROM public.ventas v
JOIN public.detalle_venta d ON d.id_venta = v.id_venta
JOIN public.productos p ON p.id_producto = d.id_producto
JOIN public.almacenes a ON a.id_almacen = v.id_almacen
JOIN public.existencias e ON e.id_producto = p.id_producto AND e.id_almacen = a.id_almacen
LEFT JOIN public.movimientos_inventario m ON m.id_producto = p.id_producto AND m.id_almacen = a.id_almacen
    AND m.fecha_movimiento = v.fecha_venta AND m.tipo_movimiento = 'SALIDA'
WHERE p.sku = 'ACC-301' AND a.id_almacen = 2
ORDER BY v.id_venta DESC LIMIT 1;

-- PRUEBA 10. Rol sin privilegios gerenciales no ejecuta reporte 1 (auditor).
BEGIN;
SET LOCAL ROLE auditor;
SET LOCAL search_path TO public;
SELECT set_config('app.almacenes', '', true);
DO $$
BEGIN
    RAISE NOTICE 'Prueba 10 - Acceso al reporte gerencial. Rol: %', CURRENT_USER;
    IF has_function_privilege(CURRENT_USER, 'public.sp_reporte_valoracion_reabastecimiento(integer,numeric)', 'EXECUTE') THEN
        RAISE EXCEPTION 'Prueba 10 fallida: el rol tiene EXECUTE';
    END IF;
    BEGIN
        PERFORM * FROM sp_reporte_valoracion_reabastecimiento(1, 10.0);
        RAISE EXCEPTION 'Prueba 10 fallida: reporte permitido';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'Acceso denegado correctamente: %', SQLERRM;
    END;
    RAISE NOTICE 'Prueba 10 correcta: reporte gerencial denegado al auditor.';
END $$;
ROLLBACK;

-- PRUEBA 11. Auditor no puede insertar productos (auditor).
BEGIN;
SET LOCAL ROLE auditor;
SET LOCAL search_path TO public;
SELECT set_config('app.almacenes', '', true);
DO $$
BEGIN
    RAISE NOTICE 'Prueba 11 - Restriccion de escritura. Rol: %', CURRENT_USER;
    IF has_table_privilege(CURRENT_USER, 'public.productos', 'INSERT') THEN
        RAISE EXCEPTION 'Prueba 11 fallida: auditor tiene INSERT';
    END IF;
    BEGIN
        INSERT INTO productos (sku,nombre,id_subcategoria,id_proveedor,costo_unitario,precio_venta)
        VALUES ('PRUEBA-11', 'Producto temporal', 1, 1, 1.00, 2.00);
        RAISE EXCEPTION 'Prueba 11 fallida: insercion permitida';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'Acceso denegado correctamente: %', SQLERRM;
    END;
    RAISE NOTICE 'Prueba 11 correcta: auditor sin permiso de escritura en productos.';
END $$;
ROLLBACK;

-- PRUEBA 12. Auditor consulta movimientos de ambos almacenes (auditor).
BEGIN;
SET LOCAL ROLE auditor;
SET LOCAL search_path TO public;
SELECT set_config('app.almacenes', '', true);
DO $$
DECLARE v_n integer; v_almacenes integer;
BEGIN
    RAISE NOTICE 'Prueba 12 - Consulta de movimientos. Rol: %', CURRENT_USER;
    SELECT count(*), count(DISTINCT id_almacen) INTO v_n, v_almacenes FROM movimientos_inventario;
    IF v_n = 0 OR v_almacenes <> 2 THEN RAISE EXCEPTION 'Prueba 12 fallida: no se ven ambos almacenes'; END IF;
    RAISE NOTICE 'Prueba 12 correcta: % movimientos en % almacenes.', v_n, v_almacenes;
END $$;
SELECT current_user AS rol_actual, m.* FROM movimientos_inventario m ORDER BY m.id_movimiento;
ROLLBACK;

-- PRUEBA 13. Auditor ejecuta reporte de rotacion Q1, categoria Electronica (auditor).
BEGIN;
SET LOCAL ROLE auditor;
SET LOCAL search_path TO public;
SELECT set_config('app.almacenes', '', true);
DO $$
DECLARE r record; v_n integer := 0;
BEGIN
    RAISE NOTICE 'Prueba 13 - Rotacion Q1 2026, categoria 2. Rol: %', CURRENT_USER;
    RAISE NOTICE 'sku | producto | categoria | stock_promedio | total_salidas | valor_salidas_usd | promedio_diario | dias_restantes | indice_rotacion | clasificacion_abc';
    FOR r IN SELECT * FROM sp_reporte_rotacion_inventario('2026-01-01'::date, '2026-03-31'::date, 2) LOOP
        v_n := v_n+1;
        IF NOT ((r.sku='ELE-101' AND r.total_salidas_unidades=45 AND r.valor_total_salidas_usd=12600.00)
                OR (r.sku='ELE-102' AND r.total_salidas_unidades=28 AND r.valor_total_salidas_usd=1820.00)) THEN
            RAISE EXCEPTION 'Prueba 13 fallida: producto o salidas inesperados';
        END IF;
        RAISE NOTICE '% | % | % | % | % | % | % | % | % | %', r.sku,r.producto,r.categoria,r.stock_promedio,
            r.total_salidas_unidades,r.valor_total_salidas_usd,r.promedio_diario_salidas,r.dias_inventario_restante,r.indice_rotacion,r.clasificacion_abc;
    END LOOP;
    IF v_n <> 2 THEN RAISE EXCEPTION 'Prueba 13 fallida: se esperaban dos productos'; END IF;
    RAISE NOTICE 'Prueba 13 correcta: reporte de rotacion disponible al auditor.';
END $$;
ROLLBACK;

-- PRUEBA 14. Reporte rechaza rango de fechas incorrecto (auditor).
BEGIN;
SET LOCAL ROLE auditor;
SET LOCAL search_path TO public;
SELECT set_config('app.almacenes', '', true);
DO $$
BEGIN
    RAISE NOTICE 'Prueba 14 - Fecha de inicio posterior a fecha fin. Rol: %', CURRENT_USER;
    BEGIN
        PERFORM * FROM sp_reporte_rotacion_inventario('2026-05-01'::date, '2026-01-01'::date, NULL);
        RAISE EXCEPTION 'Prueba 14 fallida: rango invalido aceptado';
    EXCEPTION WHEN SQLSTATE '22007' THEN
        IF SQLERRM NOT LIKE 'La fecha de inicio (%) no puede ser posterior a la fecha fin (%).%' THEN RAISE; END IF;
        RAISE NOTICE 'Error esperado: %', SQLERRM;
    END;
    RAISE NOTICE 'Prueba 14 correcta: rango de fechas invalido rechazado.';
END $$;
ROLLBACK;

-- PRUEBA 15. Restriccion de las rutinas transaccionales (auditor).
-- Comprobar que se deniegue EXECUTE sobre ambas rutinas, sin modificar el inventario.
BEGIN;
SET LOCAL ROLE auditor;
SET LOCAL search_path TO public;
DO $$
BEGIN
    RAISE NOTICE 'Prueba 15 - Restricciones del auditor. Rol: %', CURRENT_USER;
    IF has_function_privilege(CURRENT_USER, 'public.sp_procesar_venta(integer,jsonb)', 'EXECUTE')
       OR has_function_privilege(CURRENT_USER, 'public.sp_transferir_inventario(integer,integer,integer,integer)', 'EXECUTE') THEN
        RAISE EXCEPTION 'Prueba 15 fallida: el auditor tiene permiso de ejecucion.';
    END IF;
    BEGIN
        PERFORM sp_procesar_venta(1, '[{"sku":"ELE-101","cantidad":2}]'::jsonb);
        RAISE EXCEPTION 'Prueba fallida: venta permitida';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'Venta denegada: %', SQLERRM;
    END;
    BEGIN
        PERFORM sp_transferir_inventario(
            (SELECT id_producto FROM productos WHERE sku = 'ELE-101'), 1, 2, 5);
        RAISE EXCEPTION 'Prueba fallida: transferencia permitida';
    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'Transferencia denegada: %', SQLERRM;
    END;
    RAISE NOTICE 'Prueba 15 correcta: ambas rutinas denegadas.';
END $$;
ROLLBACK;

-- CONSULTA FINAL: confirma los saldos persistentes tras las pruebas 5 y 9.
SELECT p.sku, a.nombre AS almacen, e.stock_actual
FROM public.existencias e JOIN public.productos p USING (id_producto)
JOIN public.almacenes a USING (id_almacen)
WHERE p.sku IN ('ELE-101','ELE-102','ACC-301')
ORDER BY p.sku, a.id_almacen;
-- FIN DEL SCRIPT. Revisar todos los mensajes de las 15 pruebas.
