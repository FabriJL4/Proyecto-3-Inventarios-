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