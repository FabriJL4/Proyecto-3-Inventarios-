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