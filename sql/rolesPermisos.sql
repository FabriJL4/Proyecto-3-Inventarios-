-- crear los roles de seguridad
CREATE ROLE db_admin NOLOGIN;

CREATE ROLE inventory_manager NOLOGIN;

CREATE ROLE auditor NOLOGIN;

-- configurar acceso a la base de datos
GRANT CONNECT ON DATABASE petit_monde
TO db_admin, inventory_manager, auditor;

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
REVOKE CONNECT ON DATABASE petit_monde FROM PUBLIC;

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