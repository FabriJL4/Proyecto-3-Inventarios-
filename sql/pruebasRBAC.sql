-- comprobar que el administrador puede crear tablas y roles
BEGIN;

SET LOCAL ROLE db_admin;

DO $$
BEGIN
    RAISE NOTICE 'Prueba 1';
END $$;

CREATE TABLE public.prueba_admin_rbac (
    id INTEGER
);

CREATE ROLE prueba_admin_temporal NOLOGIN;

SELECT current_user AS rol_actual;

ROLLBACK;


-- comprobar que el administrador puede ejecutar el reporte gerencial
BEGIN;

SET LOCAL ROLE db_admin;

DO $$
BEGIN
    RAISE NOTICE 'Prueba 1: ejecucion del reporte gerencial';
END $$;

SELECT
    current_user AS rol_actual,
    r.*
FROM sp_reporte_valoracion_reabastecimiento(1, 10.0) AS r;

ROLLBACK;


-- comprobar que el gestor no pueda crear roles
BEGIN;

SET LOCAL ROLE inventory_manager;

DO $$
BEGIN
    RAISE NOTICE 'Prueba 2';

    BEGIN
        EXECUTE 'CREATE ROLE prueba_temporal_rbac NOLOGIN';

        RAISE NOTICE 'Prueba fallida: el gestor pudo crear un rol';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'Acceso denegado correctamente: %', SQLERRM;
    END;
END $$;

ROLLBACK;



-- comprobar que el auditor puede consultar movimientos
SET ROLE auditor;

DO $$
BEGIN
    RAISE NOTICE 'Prueba 12';
END $$;

SELECT
    current_user AS rol_actual,
    m.*
FROM movimientos_inventario AS m;

RESET ROLE;

-- comprobar que el auditor no pueda insertar productos
SET ROLE auditor;

DO $$
BEGIN
    RAISE NOTICE 'Prueba 11';

    BEGIN
        INSERT INTO productos DEFAULT VALUES;

        RAISE NOTICE 'Prueba fallida: el auditor tiene permiso de insercion';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'Acceso denegado correctamente: %', SQLERRM;
    END;
END $$;

RESET ROLE;


-- comprobar que el auditor no pueda ejecutar ventas ni transferencias
BEGIN;

SET LOCAL ROLE auditor;

DO $$
BEGIN
    RAISE NOTICE 'Prueba 15';

    -- comprobar el bloqueo de ventas
    BEGIN
        PERFORM sp_procesar_venta(
            1,
            '[{"sku":"ELE-101","cantidad":1}]'::jsonb
        );

        RAISE NOTICE 'Prueba fallida: el auditor pudo procesar una venta';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'Venta bloqueada correctamente: %', SQLERRM;
    END;

    -- comprobar el bloqueo de transferencias
    BEGIN
        PERFORM sp_transferir_inventario(1, 1, 2, 1);

        RAISE NOTICE 'Prueba fallida: el auditor pudo realizar una transferencia';

    EXCEPTION
        WHEN insufficient_privilege THEN
            RAISE NOTICE 'Transferencia bloqueada correctamente: %', SQLERRM;
    END;
END $$;

ROLLBACK;