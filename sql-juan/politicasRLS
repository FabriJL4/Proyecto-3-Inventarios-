-- =====================================================================
-- FASE 3: SEGURIDAD A NIVEL DE FILA (RLS) - PostgreSQL
-- Cada sesión declara sus almacenes en app.almacenes, p. ej.:
--   SELECT set_config('app.almacenes', '2', false);
-- Las políticas filtran las filas según esa variable.
--   inventory_manager: solo sus almacenes (sin declarar, no ve nada)
--   auditor:           solo lectura; todo, o solo su zona si la declara
--   db_admin:          sin restricción (propietario de las tablas)
-- =====================================================================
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

-- Una transferencia toca DOS almacenes:
--   ver  -> basta con tener acceso a uno de los dos
--   crear -> hay que tener acceso a los dos (origen y destino)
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
