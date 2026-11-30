CREATE TABLE dim.tienda (
    tienda_id       INT IDENTITY(1,1) NOT NULL,
    codigo_tienda   VARCHAR(10)       NOT NULL,
    nombre_tienda   VARCHAR(80)       NOT NULL,
    region          VARCHAR(40)       NOT NULL,
    ciudad          VARCHAR(60)       NOT NULL,
    formato         VARCHAR(30)       NOT NULL,
    fecha_apertura  DATE              NOT NULL,
    activa          BIT               NOT NULL CONSTRAINT DF_tienda_activa DEFAULT 1,

    CONSTRAINT PK_tienda        PRIMARY KEY (tienda_id),
    CONSTRAINT UQ_tienda_codigo UNIQUE (codigo_tienda)
);

CREATE TABLE dim.vendedor (
    vendedor_id      INT IDENTITY(1,1) NOT NULL,
    codigo_vendedor  VARCHAR(10)       NOT NULL,
    nombre_completo  VARCHAR(100)      NOT NULL,
    tienda_id        INT               NOT NULL,
    cargo            VARCHAR(30)       NOT NULL,
    fecha_ingreso    DATE              NOT NULL,
    activo           BIT               NOT NULL CONSTRAINT DF_vendedor_activo DEFAULT 1,

    CONSTRAINT PK_vendedor        PRIMARY KEY (vendedor_id),
    CONSTRAINT UQ_vendedor_codigo UNIQUE (codigo_vendedor),
    CONSTRAINT FK_vendedor_tienda FOREIGN KEY (tienda_id)
        REFERENCES dim.tienda (tienda_id)
);

CREATE TABLE dim.producto (
    producto_id       INT IDENTITY(1,1) NOT NULL,
    codigo_producto   VARCHAR(10)       NOT NULL,
    nombre_producto   VARCHAR(80)       NOT NULL,
    categoria         VARCHAR(40)       NOT NULL,
    precio_referencia DECIMAL(10,2)     NOT NULL,

    CONSTRAINT PK_producto        PRIMARY KEY (producto_id),
    CONSTRAINT UQ_producto_codigo UNIQUE (codigo_producto),
    CONSTRAINT CK_producto_precio CHECK (precio_referencia >= 0)
);

CREATE TABLE dim.calendario (
    fecha            DATE        NOT NULL,
    anio             SMALLINT    NOT NULL,
    mes              TINYINT     NOT NULL,
    nombre_mes       VARCHAR(15) NOT NULL,
    anio_mes         CHAR(7)     NOT NULL,   -- formato 'YYYY-MM'
    inicio_mes       DATE        NOT NULL,
    semana_iso       TINYINT     NOT NULL,
    dia_semana       TINYINT     NOT NULL,   -- 1 = lunes ... 7 = domingo
    nombre_dia       VARCHAR(15) NOT NULL,
    es_fin_de_semana BIT         NOT NULL,

    CONSTRAINT PK_calendario PRIMARY KEY (fecha),
    CONSTRAINT CK_calendario_mes CHECK (mes BETWEEN 1 AND 12),
    CONSTRAINT CK_calendario_dia CHECK (dia_semana BETWEEN 1 AND 7)
);


SELECT s.name AS esquema, t.name AS tabla
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name IN ('dim', 'fact')
ORDER BY s.name, t.name;


CREATE TABLE fact.ventas (
    venta_id      BIGINT IDENTITY(1,1) NOT NULL,
    operacion_id  VARCHAR(20)          NOT NULL,
    fecha         DATE                 NOT NULL,
    tienda_id     INT                  NOT NULL,
    vendedor_id   INT                  NOT NULL,
    producto_id   INT                  NOT NULL,
    cantidad      INT                  NOT NULL,
    monto         DECIMAL(12,2)        NOT NULL,

    CONSTRAINT PK_ventas          PRIMARY KEY (venta_id),
    CONSTRAINT UQ_ventas_grano    UNIQUE (operacion_id, producto_id),
    CONSTRAINT FK_ventas_calendario FOREIGN KEY (fecha)       REFERENCES dim.calendario (fecha),
    CONSTRAINT FK_ventas_tienda     FOREIGN KEY (tienda_id)   REFERENCES dim.tienda (tienda_id),
    CONSTRAINT FK_ventas_vendedor   FOREIGN KEY (vendedor_id) REFERENCES dim.vendedor (vendedor_id),
    CONSTRAINT FK_ventas_producto   FOREIGN KEY (producto_id) REFERENCES dim.producto (producto_id),
    CONSTRAINT CK_ventas_cantidad   CHECK (cantidad > 0),
    CONSTRAINT CK_ventas_monto      CHECK (monto >= 0)
);



CREATE NONCLUSTERED INDEX IX_ventas_fecha    ON fact.ventas (fecha);
CREATE NONCLUSTERED INDEX IX_ventas_tienda   ON fact.ventas (tienda_id);
CREATE NONCLUSTERED INDEX IX_ventas_vendedor ON fact.ventas (vendedor_id);



CREATE TABLE fact.meta_vendedor (
    vendedor_id    INT           NOT NULL,
    inicio_mes     DATE          NOT NULL,
    meta_monto     DECIMAL(12,2) NOT NULL,
    meta_unidades  INT           NOT NULL,

    CONSTRAINT PK_meta_vendedor PRIMARY KEY (vendedor_id, inicio_mes),
    CONSTRAINT FK_meta_vendedor_vendedor   FOREIGN KEY (vendedor_id) REFERENCES dim.vendedor (vendedor_id),
    CONSTRAINT FK_meta_vendedor_calendario FOREIGN KEY (inicio_mes)  REFERENCES dim.calendario (fecha),
    CONSTRAINT CK_meta_vendedor_dia1   CHECK (DAY(inicio_mes) = 1),
    CONSTRAINT CK_meta_vendedor_monto  CHECK (meta_monto >= 0),
    CONSTRAINT CK_meta_vendedor_unid   CHECK (meta_unidades >= 0)
);


CREATE TABLE fact.meta_tienda (
    tienda_id      INT           NOT NULL,
    inicio_mes     DATE          NOT NULL,
    meta_monto     DECIMAL(12,2) NOT NULL,
    meta_unidades  INT           NOT NULL,

    CONSTRAINT PK_meta_tienda PRIMARY KEY (tienda_id, inicio_mes),
    CONSTRAINT FK_meta_tienda_tienda     FOREIGN KEY (tienda_id)  REFERENCES dim.tienda (tienda_id),
    CONSTRAINT FK_meta_tienda_calendario FOREIGN KEY (inicio_mes) REFERENCES dim.calendario (fecha),
    CONSTRAINT CK_meta_tienda_dia1   CHECK (DAY(inicio_mes) = 1),
    CONSTRAINT CK_meta_tienda_monto  CHECK (meta_monto >= 0),
    CONSTRAINT CK_meta_tienda_unid   CHECK (meta_unidades >= 0)
);

SELECT s.name AS esquema, t.name AS tabla
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name IN ('dim', 'fact')
ORDER BY s.name, t.name;


SELECT
    OBJECT_SCHEMA_NAME(fk.parent_object_id) + '.' + OBJECT_NAME(fk.parent_object_id)         AS tabla_hija,
    OBJECT_SCHEMA_NAME(fk.referenced_object_id) + '.' + OBJECT_NAME(fk.referenced_object_id) AS tabla_padre,
    fk.name AS llave_foranea
FROM sys.foreign_keys fk
ORDER BY tabla_hija, tabla_padre;

USE TEX_Sales_Intelligence;
GO







WITH fechas AS (
    SELECT CAST('2026-08-01' AS DATE) AS fecha
    UNION ALL
    SELECT DATEADD(DAY, 1, fecha) FROM fechas WHERE fecha < '2026-10-31'
),
base AS (
    SELECT
        fecha,
        (DATEDIFF(DAY, '19000101', fecha) % 7) + 1 AS dia_iso   -- 1 = lunes ... 7 = domingo
    FROM fechas
)
INSERT INTO dim.calendario
    (fecha, anio, mes, nombre_mes, anio_mes, inicio_mes,
     semana_iso, dia_semana, nombre_dia, es_fin_de_semana)
SELECT
    fecha,
    YEAR(fecha),
    MONTH(fecha),
    CHOOSE(MONTH(fecha), 'Enero','Febrero','Marzo','Abril','Mayo','Junio',
                         'Julio','Agosto','Septiembre','Octubre','Noviembre','Diciembre'),
    CONVERT(CHAR(7), fecha, 23),
    DATEFROMPARTS(YEAR(fecha), MONTH(fecha), 1),
    DATEPART(ISO_WEEK, fecha),
    dia_iso,
    CHOOSE(dia_iso, 'Lunes','Martes','Miércoles','Jueves','Viernes','Sábado','Domingo'),
    CASE WHEN dia_iso IN (6, 7) THEN 1 ELSE 0 END
FROM base
OPTION (MAXRECURSION 0);


INSERT INTO dim.tienda
    (codigo_tienda, nombre_tienda, region, ciudad, formato, fecha_apertura)
VALUES
('T-001', 'TEX Piura Centro',     'Piura',       'Piura',      'Tienda calle', '2018-03-12'),
('T-002', 'TEX Piura Mall Norte', 'Piura',       'Piura',      'Mall',         '2019-09-20'),
('T-003', 'TEX Piura Sur',        'Piura',       'Piura',      'Isla',         '2021-04-15'),
('T-004', 'TEX Castilla',         'Piura',       'Castilla',   'Tienda calle', '2020-02-01'),
('T-005', 'TEX Sullana Centro',   'Piura',       'Sullana',    'Tienda calle', '2017-11-05'),
('T-006', 'TEX Sullana Mall',     'Piura',       'Sullana',    'Mall',         '2022-06-18'),
('T-007', 'TEX Paita',            'Piura',       'Paita',      'Isla',         '2021-12-03'),
('T-008', 'TEX Talara',           'Piura',       'Talara',     'Tienda calle', '2019-05-27'),
('T-009', 'TEX Chulucanas',       'Piura',       'Chulucanas', 'Isla',         '2023-01-14'),
('T-010', 'TEX Tumbes Centro',    'Tumbes',      'Tumbes',     'Tienda calle', '2018-08-09'),
('T-011', 'TEX Tumbes Mall',      'Tumbes',      'Tumbes',     'Mall',         '2022-10-22'),
('T-012', 'TEX Chiclayo Centro',  'Lambayeque',  'Chiclayo',   'Tienda calle', '2016-07-30'),
('T-013', 'TEX Chiclayo Mall',    'Lambayeque',  'Chiclayo',   'Mall',         '2020-11-11'),
('T-014', 'TEX Trujillo Centro',  'La Libertad', 'Trujillo',   'Tienda calle', '2019-03-08'),
('T-015', 'TEX Trujillo Mall',    'La Libertad', 'Trujillo',   'Mall',         '2023-08-25');



INSERT INTO dim.producto
    (codigo_producto, nombre_producto, categoria, precio_referencia)
VALUES
('P-01', 'Chip prepago',                  'Prepago',        10.00),
('P-02', 'Línea postpago nueva',          'Postpago',       59.00),
('P-03', 'Portabilidad postpago',         'Portabilidad',   49.00),
('P-04', 'Smartphone gama de entrada',    'Equipos',       399.00),
('P-05', 'Smartphone gama media',         'Equipos',       899.00),
('P-06', 'Smartphone gama alta',          'Equipos',      2499.00),
('P-07', 'Router 4G',                     'Internet hogar', 199.00),
('P-08', 'Plan internet hogar fibra',     'Internet hogar',  79.00),
('P-09', 'Accesorios',                    'Accesorios',      35.00),
('P-10', 'Protección de equipo',          'Servicios',       25.00);




-- 1) Calendario: esperamos 92 días, del 2026-08-01 al 2026-10-31
SELECT COUNT(*) AS dias, MIN(fecha) AS desde, MAX(fecha) AS hasta
FROM dim.calendario;

-- 2) Días por mes: esperamos 31, 30 y 31
SELECT anio_mes, COUNT(*) AS dias
FROM dim.calendario
GROUP BY anio_mes
ORDER BY anio_mes;

-- 3) Días de fin de semana: esperamos 27
SELECT SUM(CAST(es_fin_de_semana AS INT)) AS dias_fin_de_semana
FROM dim.calendario;

-- 4) Tiendas por región: esperamos Piura 9, Tumbes 2, Lambayeque 2, La Libertad 2
SELECT region, COUNT(*) AS tiendas
FROM dim.tienda
GROUP BY region
ORDER BY tiendas DESC;

-- 5) Productos: esperamos 10 filas
SELECT COUNT(*) AS productos FROM dim.producto;

select * from dim.tienda;


USE TEX_Sales_Intelligence;
GO

CREATE SCHEMA stg;
GO

CREATE TABLE stg.vendedor_semilla (
    codigo_vendedor      VARCHAR(10)  NOT NULL,
    nombre_completo      VARCHAR(100) NOT NULL,
    codigo_tienda        VARCHAR(10)  NOT NULL,
    cargo                VARCHAR(30)  NOT NULL,
    perfil               VARCHAR(20)  NOT NULL,
    factor_productividad DECIMAL(4,2) NOT NULL,
    ingreso_fijo         DATE         NULL,
    activo               BIT NOT NULL CONSTRAINT DF_semilla_activo DEFAULT 1,
    activo_ago           BIT NOT NULL CONSTRAINT DF_semilla_ago    DEFAULT 1,
    activo_sep           BIT NOT NULL CONSTRAINT DF_semilla_sep    DEFAULT 1,
    activo_oct           BIT NOT NULL CONSTRAINT DF_semilla_oct    DEFAULT 1,

    CONSTRAINT PK_vendedor_semilla PRIMARY KEY (codigo_vendedor),
    CONSTRAINT FK_semilla_tienda   FOREIGN KEY (codigo_tienda)
        REFERENCES dim.tienda (codigo_tienda),
    CONSTRAINT CK_semilla_perfil   CHECK (perfil IN ('Estrella','Normal','Rezagado','Baja actividad'))
);
GO

INSERT INTO stg.vendedor_semilla
    (codigo_vendedor, nombre_completo, codigo_tienda, cargo, perfil, factor_productividad)
VALUES
-- T-001 Piura Centro
('V-001','Carlos Alberto Ramírez Vega',      'T-001','Asesor senior',   'Estrella', 1.60),
('V-002','Lucía Fernanda Torres Medina',     'T-001','Asesor comercial','Normal',   1.05),
('V-003','Jorge Luis Castillo Ríos',         'T-001','Asesor comercial','Normal',   0.95),
('V-004','Mariela Soto Chávez',              'T-001','Asesor comercial','Normal',   1.10),
('V-005','Diego Armando Paredes León',       'T-001','Asesor comercial','Rezagado', 0.60),
-- T-002 Piura Mall Norte
('V-006','Andrea Valeria Quispe Huamán',     'T-002','Asesor senior',   'Estrella', 1.70),
('V-007','Renzo Gabriel Flores Alva',        'T-002','Asesor senior',   'Estrella', 1.50),
('V-008','Katherine Díaz Montalvo',          'T-002','Asesor comercial','Normal',   1.15),
('V-009','Luis Miguel Cárdenas Pinto',       'T-002','Asesor comercial','Normal',   1.05),
('V-010','Rosa Elena Mendoza Ruiz',          'T-002','Asesor comercial','Normal',   1.00),
-- T-003 Piura Sur
('V-011','Hugo Sebastián Navarro Aguirre',   'T-003','Asesor comercial','Rezagado', 0.55),
('V-012','Paola Andrea Salazar Vilca',       'T-003','Asesor comercial','Rezagado', 0.70),
('V-013','Víctor Raúl Herrera Luna',         'T-003','Asesor comercial','Normal',   0.90),
-- T-004 Castilla
('V-014','Milagros Del Pilar Zapata Neira',  'T-004','Asesor senior',   'Normal',   1.10),
('V-015','Cristian Joel Ochoa Farfán',       'T-004','Asesor comercial','Normal',   1.00),
('V-016','Fiorella Gutiérrez Sandoval',      'T-004','Asesor comercial','Normal',   0.95),
('V-017','Eduardo Martín Palacios Ugarte',   'T-004','Asesor comercial','Rezagado', 0.65),
-- T-005 Sullana Centro
('V-018','Gladys Marleny Rojas Cevallos',    'T-005','Asesor senior',   'Estrella', 1.45),
('V-019','Anthony Brandon Vásquez Tello',    'T-005','Asesor comercial','Normal',   1.05),
('V-020','Yessenia Carbajal Mogollón',       'T-005','Asesor comercial','Normal',   1.00),
('V-021','Pedro Pablo Sánchez Ordinola',     'T-005','Asesor comercial','Normal',   0.95),
-- T-006 Sullana Mall
('V-022','Natalia Isabel Córdova Reyes',     'T-006','Asesor senior',   'Normal',   1.15),
('V-023','Marco Antonio Alvarado Sullón',    'T-006','Asesor comercial','Normal',   1.05),
('V-024','Daniela Stefany Chunga Peña',      'T-006','Asesor comercial','Normal',   1.00),
('V-025','Jesús David Anchundia Calle',      'T-006','Asesor comercial','Normal',   0.90),
('V-026','Karen Liliana Montero Ato',        'T-006','Asesor comercial','Rezagado', 0.60),
-- T-007 Paita
('V-027','Wilmer Enrique Távara Alcas',      'T-007','Asesor comercial','Rezagado', 0.50),
('V-028','Juana Rosario Chira Yarlequé',     'T-007','Asesor comercial','Normal',   0.85),
('V-029','Álvaro Jesús Seminario Ramos',     'T-007','Asesor comercial','Rezagado', 0.65),
-- T-008 Talara
('V-030','Sandra Patricia Albán Quiroga',    'T-008','Asesor senior',   'Normal',   1.10),
('V-031','Roberto Carlos Zeta Imán',         'T-008','Asesor comercial','Normal',   1.00),
('V-032','Evelyn Johana Farías Lizano',      'T-008','Asesor comercial','Normal',   0.95),
('V-033','Brayan Smith Ruiz Maza',           'T-008','Asesor comercial','Rezagado', 0.70),
-- T-009 Chulucanas
('V-034','Nelly Soledad Jiménez Cruz',       'T-009','Asesor comercial','Rezagado', 0.60),
('V-035','Fabián Ernesto Cruz Neyra',        'T-009','Asesor comercial','Normal',   0.90),
('V-036','Ingrid Tatiana Calderón Panta',    'T-009','Asesor comercial','Rezagado', 0.55),
-- T-010 Tumbes Centro
('V-037','Maribel Cecilia Cunya Rosales',    'T-010','Asesor senior',   'Normal',   1.10),
('V-038','Joel Ricardo Ramos Heredia',       'T-010','Asesor comercial','Normal',   1.00),
('V-039','Alejandra Nicole Gonzales Ruiz',   'T-010','Asesor comercial','Normal',   0.95),
('V-040','Gianfranco Neyra Aponte',          'T-010','Asesor comercial','Normal',   0.90),
-- T-011 Tumbes Mall
('V-041','Teresa Johana Bances Arévalo',     'T-011','Asesor senior',   'Normal',   1.15),
('V-042','Franklin Edwin Pozo Cabrejos',     'T-011','Asesor comercial','Normal',   1.05),
('V-043','Miriam Alexandra Larrea Silupú',   'T-011','Asesor comercial','Normal',   1.00),
('V-044','Sergio Andrés Burga Nole',         'T-011','Asesor comercial','Rezagado', 0.65),
-- T-012 Chiclayo Centro
('V-045','Claudia Beatriz Fernández Lozada', 'T-012','Asesor senior',   'Estrella', 1.75),
('V-046','Orlando Jesús Tarrillo Bravo',     'T-012','Asesor comercial','Estrella', 1.45),
('V-047','Pamela Rocío Llontop Sánchez',     'T-012','Asesor comercial','Normal',   1.10),
('V-048','Henry Wilder Campos Muro',         'T-012','Asesor comercial','Normal',   1.05),
-- T-013 Chiclayo Mall
('V-049','Sofía Alejandra Chávarry Díaz',    'T-013','Asesor senior',   'Normal',   1.20),
('V-050','Raúl Fernando Santamaría Núñez',   'T-013','Asesor comercial','Normal',   1.00),
('V-051','Lizbeth Carolina Ayasta Cieza',    'T-013','Asesor comercial','Normal',   0.95),
('V-052','Omar Alexis Monteza Gil',          'T-013','Asesor comercial','Rezagado', 0.60),
-- T-014 Trujillo Centro
('V-053','Valeria Estefanía Arroyo Lescano', 'T-014','Asesor senior',   'Normal',   1.15),
('V-054','Jhon Anderson Sifuentes Polo',     'T-014','Asesor comercial','Normal',   1.05),
('V-055','Yuliana Mercedes Rodríguez Ñique', 'T-014','Asesor comercial','Normal',   1.00),
('V-056','Kevin Joaquín Liñán Cabanillas',   'T-014','Asesor comercial','Baja actividad', 0.25),
-- T-015 Trujillo Mall
('V-057','Camila Fernanda Zavaleta Paredes', 'T-015','Asesor senior',   'Estrella', 1.55),
('V-058','Ricardo Manuel Gamarra Vera',      'T-015','Asesor comercial','Normal',   1.05),
('V-059','Stephanie Lucero Vargas Alayo',    'T-015','Asesor comercial','Normal',   1.00),
('V-060','Aldo Giancarlo Espejo Reyes',      'T-015','Asesor comercial','Normal',   0.95);
GO



-- V-021: renunció a fin de septiembre → sin ventas en octubre y marcado como inactivo en planilla
UPDATE stg.vendedor_semilla
SET activo = 0, activo_oct = 0
WHERE codigo_vendedor = 'V-021';

-- V-028: licencia en septiembre → sin ventas ese mes, pero sigue en planilla
UPDATE stg.vendedor_semilla
SET activo_sep = 0
WHERE codigo_vendedor = 'V-028';

-- V-040: ingresó el 2 de septiembre → sin ventas en agosto
UPDATE stg.vendedor_semilla
SET activo_ago = 0, ingreso_fijo = '2026-09-02'
WHERE codigo_vendedor = 'V-040';





INSERT INTO dim.vendedor
    (codigo_vendedor, nombre_completo, tienda_id, cargo, fecha_ingreso, activo)
SELECT
    s.codigo_vendedor,
    s.nombre_completo,
    t.tienda_id,
    s.cargo,
    COALESCE(
        s.ingreso_fijo,
        DATEADD(DAY,
                ABS(CAST(CHECKSUM(s.codigo_vendedor) AS BIGINT))
                    % DATEDIFF(DAY, t.fecha_apertura, '2026-06-01'),
                t.fecha_apertura)
    ),
    s.activo
FROM stg.vendedor_semilla s
JOIN dim.tienda t
    ON t.codigo_tienda = s.codigo_tienda
ORDER BY s.codigo_vendedor;





-- 1) Total de vendedores: esperamos 60
SELECT COUNT(*) AS vendedores FROM dim.vendedor;

-- 2) Vendedores por tienda
SELECT t.codigo_tienda, COUNT(*) AS vendedores
FROM dim.vendedor v
JOIN dim.tienda t ON t.tienda_id = v.tienda_id
GROUP BY t.codigo_tienda
ORDER BY t.codigo_tienda;

-- 3) Por cargo: esperamos 13 senior y 47 comerciales
SELECT cargo, COUNT(*) AS vendedores
FROM dim.vendedor
GROUP BY cargo;

-- 4) Por perfil: esperamos Estrella 7, Normal 40, Rezagado 12, Baja actividad 1
SELECT perfil, COUNT(*) AS vendedores
FROM stg.vendedor_semilla
GROUP BY perfil
ORDER BY vendedores DESC;

-- 5) Ingresos anteriores a la apertura de la tienda: esperamos 0
SELECT COUNT(*) AS ingresos_invalidos
FROM dim.vendedor v
JOIN dim.tienda t ON t.tienda_id = v.tienda_id
WHERE v.fecha_ingreso < t.fecha_apertura;

-- 6) Casos especiales: esperamos V-021, V-028 y V-040
SELECT codigo_vendedor, activo, activo_ago, activo_sep, activo_oct
FROM stg.vendedor_semilla
WHERE activo = 0 OR activo_ago = 0 OR activo_sep = 0 OR activo_oct = 0;



SELECT t.codigo_tienda, COUNT(*) AS vendedores
FROM dim.vendedor v
JOIN dim.tienda t ON t.tienda_id = v.tienda_id
GROUP BY t.codigo_tienda
ORDER BY t.codigo_tienda;

SELECT cargo, COUNT(*) AS vendedores
FROM dim.vendedor
GROUP BY cargo;

SELECT perfil, COUNT(*) AS vendedores
FROM stg.vendedor_semilla
GROUP BY perfil
ORDER BY vendedores DESC;

SELECT COUNT(*) AS ingresos_invalidos
FROM dim.vendedor v
JOIN dim.tienda t ON t.tienda_id = v.tienda_id
WHERE v.fecha_ingreso < t.fecha_apertura;



SELECT codigo_vendedor, activo, activo_ago, activo_sep, activo_oct
FROM stg.vendedor_semilla
WHERE activo = 0 OR activo_ago = 0 OR activo_sep = 0 OR activo_oct = 0;



USE TEX_Sales_Intelligence;
GO

INSERT INTO fact.meta_vendedor (vendedor_id, inicio_mes, meta_monto, meta_unidades)
SELECT
    v.vendedor_id,
    m.inicio_mes,
    x.meta_monto,
    CAST(ROUND(x.meta_monto / 120.0, 0) AS INT)
FROM dim.vendedor v
CROSS JOIN (
    SELECT fecha AS inicio_mes
    FROM dim.calendario
    WHERE DAY(fecha) = 1
) m
CROSS APPLY (
    SELECT ROUND(
        CASE v.cargo WHEN 'Asesor senior' THEN 38000.0 ELSE 30000.0 END
        * CASE MONTH(m.inicio_mes) WHEN 8 THEN 1.00 WHEN 9 THEN 1.04 ELSE 1.08 END
        * (0.95 + (ABS(CAST(CHECKSUM(v.codigo_vendedor, m.inicio_mes) AS BIGINT)) % 11) / 100.0),
        -2) AS meta_monto
) x
WHERE v.fecha_ingreso <= EOMONTH(m.inicio_mes)               -- no hay meta antes de ingresar
  AND NOT (v.activo = 0 AND m.inicio_mes = '2026-10-01');    -- dado de baja: sin meta en octubre












  INSERT INTO fact.meta_tienda (tienda_id, inicio_mes, meta_monto, meta_unidades)
SELECT
    t.tienda_id,
    mv.inicio_mes,
    ROUND(SUM(mv.meta_monto) * c.coef, -2),
    CAST(ROUND(SUM(mv.meta_unidades) * c.coef, 0) AS INT)
FROM fact.meta_vendedor mv
JOIN dim.vendedor v ON v.vendedor_id = mv.vendedor_id
JOIN dim.tienda   t ON t.tienda_id   = v.tienda_id
CROSS APPLY (
    SELECT CASE t.formato
               WHEN 'Mall'         THEN 1.08
               WHEN 'Tienda calle' THEN 1.03
               ELSE 1.00
           END AS coef
) c
GROUP BY t.tienda_id, mv.inicio_mes, c.coef;


SELECT 'meta_vendedor' AS tabla, COUNT(*) AS filas FROM fact.meta_vendedor
UNION ALL
SELECT 'meta_tienda',            COUNT(*)          FROM fact.meta_tienda;











SELECT v.codigo_vendedor, m.inicio_mes
FROM dim.vendedor v
CROSS JOIN (SELECT fecha AS inicio_mes FROM dim.calendario WHERE DAY(fecha) = 1) m
WHERE NOT EXISTS (
    SELECT 1 FROM fact.meta_vendedor mv
    WHERE mv.vendedor_id = v.vendedor_id AND mv.inicio_mes = m.inicio_mes
);






SELECT inicio_mes,
       SUM(meta_monto)     AS meta_monto_vendedores,
       SUM(meta_unidades)  AS meta_unidades_vendedores
FROM fact.meta_vendedor
GROUP BY inicio_mes
ORDER BY inicio_mes;






SELECT t.formato,
       ROUND(SUM(mt.meta_monto) / SUM(mv.suma_vendedores), 3) AS ratio
FROM fact.meta_tienda mt
JOIN dim.tienda t ON t.tienda_id = mt.tienda_id
JOIN (
    SELECT v.tienda_id, m.inicio_mes, SUM(m.meta_monto) AS suma_vendedores
    FROM fact.meta_vendedor m
    JOIN dim.vendedor v ON v.vendedor_id = m.vendedor_id
    GROUP BY v.tienda_id, m.inicio_mes
) mv ON mv.tienda_id = mt.tienda_id AND mv.inicio_mes = mt.inicio_mes
GROUP BY t.formato;





SELECT v.cargo, MIN(mv.meta_monto) AS minima, MAX(mv.meta_monto) AS maxima
FROM fact.meta_vendedor mv
JOIN dim.vendedor v ON v.vendedor_id = mv.vendedor_id
GROUP BY v.cargo;












USE TEX_Sales_Intelligence;
GO

CREATE FUNCTION stg.fn_aleatorio (@semilla VARCHAR(200))
RETURNS DECIMAL(7,6)
AS
BEGIN
    RETURN (ABS(CAST(CAST(SUBSTRING(HASHBYTES('MD5', @semilla), 1, 4) AS INT) AS BIGINT))
            % 1000000) / 1000000.0;
END;
GO

CREATE TABLE stg.tendencia_tienda (
    codigo_tienda VARCHAR(10)  NOT NULL,
    factor_ago    DECIMAL(4,2) NOT NULL DEFAULT 1.00,
    factor_sep    DECIMAL(4,2) NOT NULL DEFAULT 1.00,
    factor_oct    DECIMAL(4,2) NOT NULL DEFAULT 1.00,
    CONSTRAINT PK_tendencia_tienda PRIMARY KEY (codigo_tienda),
    CONSTRAINT FK_tendencia_tienda FOREIGN KEY (codigo_tienda)
        REFERENCES dim.tienda (codigo_tienda)
);
GO

INSERT INTO stg.tendencia_tienda (codigo_tienda)
SELECT codigo_tienda FROM dim.tienda;

UPDATE stg.tendencia_tienda
SET factor_ago = 0.85, factor_sep = 1.00, factor_oct = 1.15
WHERE codigo_tienda = 'T-010';   -- tienda que mejora

UPDATE stg.tendencia_tienda
SET factor_ago = 1.15, factor_sep = 1.00, factor_oct = 0.80
WHERE codigo_tienda = 'T-008';   -- tienda que cae

















DROP TABLE IF EXISTS stg.venta_dia;
GO

CREATE TABLE stg.venta_dia (
    vendedor_id    INT  NOT NULL,
    fecha          DATE NOT NULL,
    tienda_id      INT  NOT NULL,
    n_operaciones  INT  NOT NULL,
    CONSTRAINT PK_venta_dia PRIMARY KEY (vendedor_id, fecha)
);
GO

INSERT INTO stg.venta_dia (vendedor_id, fecha, tienda_id, n_operaciones)
SELECT vendedor_id, fecha, tienda_id, n_operaciones
FROM (
    SELECT
        v.vendedor_id,
        c.fecha,
        v.tienda_id,
        CAST(FLOOR(
            x.lambda * (0.7 + 0.6 * stg.fn_aleatorio(
                            CONCAT(v.codigo_vendedor, '|', CONVERT(CHAR(8), c.fecha, 112), '|a')))
            + stg.fn_aleatorio(
                            CONCAT(v.codigo_vendedor, '|', CONVERT(CHAR(8), c.fecha, 112), '|b'))
        ) AS INT) AS n_operaciones
    FROM dim.vendedor v
    JOIN stg.vendedor_semilla s  ON s.codigo_vendedor = v.codigo_vendedor
    JOIN dim.tienda t            ON t.tienda_id       = v.tienda_id
    JOIN stg.tendencia_tienda tt ON tt.codigo_tienda  = t.codigo_tienda
    CROSS JOIN dim.calendario c
    CROSS APPLY (
        SELECT 5.0E0
             * s.factor_productividad
             * CASE v.cargo WHEN 'Asesor senior' THEN 1.25 ELSE 1.00 END
             * CHOOSE(c.dia_semana, 0.85, 0.85, 0.90, 0.95, 1.10, 1.35, 1.00)
             * CASE c.mes WHEN 8 THEN 1.00 WHEN 9 THEN 1.04 ELSE 1.07 END
             * CASE WHEN c.fecha >= DATEADD(DAY, -4, EOMONTH(c.fecha)) THEN 1.20 ELSE 1.00 END
             * CASE c.mes WHEN 8 THEN tt.factor_ago WHEN 9 THEN tt.factor_sep ELSE tt.factor_oct END
             AS lambda
    ) x
    WHERE c.fecha >= v.fecha_ingreso
      AND c.dia_semana <> 1 + CAST(stg.fn_aleatorio(CONCAT(v.codigo_vendedor, '|descanso')) * 4 AS INT)
      AND CASE c.mes WHEN 8 THEN s.activo_ago WHEN 9 THEN s.activo_sep ELSE s.activo_oct END = 1
) q
WHERE n_operaciones > 0;








DROP TABLE IF EXISTS stg.operacion;
GO

CREATE TABLE stg.operacion (
    operacion_id  VARCHAR(20) NOT NULL,
    fecha         DATE        NOT NULL,
    tienda_id     INT         NOT NULL,
    vendedor_id   INT         NOT NULL,
    n_lineas      TINYINT     NOT NULL,
    CONSTRAINT PK_stg_operacion PRIMARY KEY (operacion_id)
);
GO

WITH numeros AS (
    SELECT TOP (40) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects
),
expandido AS (
    SELECT d.vendedor_id, d.fecha, d.tienda_id, nu.n AS orden_dia
    FROM stg.venta_dia d
    JOIN numeros nu ON nu.n <= d.n_operaciones
),
numerado AS (
    SELECT e.*,
           ROW_NUMBER() OVER (ORDER BY e.fecha, e.vendedor_id, e.orden_dia) AS correlativo
    FROM expandido e
)
INSERT INTO stg.operacion (operacion_id, fecha, tienda_id, vendedor_id, n_lineas)
SELECT
    'OP-' + RIGHT('000000' + CAST(correlativo AS VARCHAR(6)), 6),
    fecha, tienda_id, vendedor_id,
    CASE WHEN r.u < 0.55 THEN 1 WHEN r.u < 0.85 THEN 2 ELSE 3 END
FROM numerado
CROSS APPLY (SELECT stg.fn_aleatorio(CONCAT('OP', correlativo, '|lineas')) AS u) r;


















DROP TABLE IF EXISTS stg.mezcla_producto;
GO

CREATE TABLE stg.mezcla_producto (
    codigo_producto VARCHAR(10)  NOT NULL,
    peso_desde      DECIMAL(5,2) NOT NULL,
    peso_hasta      DECIMAL(5,2) NOT NULL,
    CONSTRAINT PK_mezcla_producto PRIMARY KEY (codigo_producto)
);
GO

INSERT INTO stg.mezcla_producto (codigo_producto, peso_desde, peso_hasta)
VALUES
('P-01',  0, 22), ('P-02', 22, 34), ('P-03', 34, 45), ('P-04', 45, 53), ('P-05', 53, 57),
('P-06', 57, 58), ('P-07', 58, 62), ('P-08', 62, 67), ('P-09', 67, 92), ('P-10', 92, 100);
GO

WITH numeros AS (
    SELECT n FROM (VALUES (1), (2), (3)) AS v(n)
),
lineas AS (
    SELECT o.operacion_id, o.fecha, o.tienda_id, o.vendedor_id, nu.n AS linea,
           stg.fn_aleatorio(CONCAT(o.operacion_id, '|', nu.n, '|prod')) * 100 AS punto
    FROM stg.operacion o
    JOIN numeros nu ON nu.n <= o.n_lineas
),
detalle AS (
    SELECT l.operacion_id, l.fecha, l.tienda_id, l.vendedor_id,
           p.producto_id, p.precio_referencia,
           CASE WHEN m.codigo_producto IN ('P-01', 'P-09')
                THEN CASE WHEN r.u_cant < 0.08 THEN 3 WHEN r.u_cant < 0.33 THEN 2 ELSE 1 END
                ELSE 1
           END AS cantidad,
           0.92 + 0.16 * r.u_precio AS factor_precio
    FROM lineas l
    JOIN stg.mezcla_producto m
         ON l.punto >= m.peso_desde AND l.punto < m.peso_hasta
    JOIN dim.producto p
         ON p.codigo_producto = m.codigo_producto
    CROSS APPLY (
        SELECT stg.fn_aleatorio(CONCAT(l.operacion_id, '|', l.linea, '|cant')) AS u_cant,
               stg.fn_aleatorio(CONCAT(l.operacion_id, '|', l.linea, '|prec')) AS u_precio
    ) r
)
INSERT INTO fact.ventas
    (operacion_id, fecha, tienda_id, vendedor_id, producto_id, cantidad, monto)
SELECT
    operacion_id, fecha, tienda_id, vendedor_id, producto_id,
    SUM(cantidad),
    CAST(SUM(cantidad * precio_referencia * factor_precio) AS DECIMAL(12,2))
FROM detalle
GROUP BY operacion_id, fecha, tienda_id, vendedor_id, producto_id
ORDER BY fecha, operacion_id, producto_id;










-- 1) Volumen general
--    esperamos del orden de 26,000-30,000 operaciones y 40,000-46,000 líneas;
--    ventas por unidad cerca de 120 (rango razonable 110-130)
SELECT COUNT(*)                     AS lineas,
       COUNT(DISTINCT operacion_id) AS operaciones,
       SUM(cantidad)                AS unidades,
       SUM(monto)                   AS ventas,
       ROUND(SUM(monto) / SUM(cantidad), 1) AS ventas_por_unidad
FROM fact.ventas;

-- 2) Cuadre entre el plan y la tabla final: las dos columnas deben ser IGUALES
SELECT (SELECT COUNT(*) FROM stg.operacion)                       AS operaciones_plan,
       (SELECT COUNT(DISTINCT operacion_id) FROM fact.ventas)     AS operaciones_fact;

-- 3) Por mes: esperamos exactamente 59 vendedores activos en cada mes
SELECT c.anio_mes,
       COUNT(DISTINCT v.operacion_id) AS operaciones,
       SUM(v.cantidad)                AS unidades,
       SUM(v.monto)                   AS ventas,
       COUNT(DISTINCT v.vendedor_id)  AS vendedores_activos
FROM fact.ventas v
JOIN dim.calendario c ON c.fecha = v.fecha
GROUP BY c.anio_mes
ORDER BY c.anio_mes;

-- 4) Vendedor-mes sin ventas: esperamos exactamente 3 filas
--    (V-040 en 2026-08, V-028 en 2026-09, V-021 en 2026-10)
SELECT v.codigo_vendedor, m.anio_mes
FROM dim.vendedor v
CROSS JOIN (SELECT DISTINCT anio_mes FROM dim.calendario) m
WHERE NOT EXISTS (
    SELECT 1
    FROM fact.ventas f
    JOIN dim.calendario c ON c.fecha = f.fecha
    WHERE f.vendedor_id = v.vendedor_id AND c.anio_mes = m.anio_mes
)
ORDER BY m.anio_mes;

-- 5) Operaciones por día de la semana: el sábado debe ser el más alto, lunes y martes los más bajos
SELECT c.dia_semana, c.nombre_dia,
       ROUND(COUNT(DISTINCT v.operacion_id) * 1.0 / COUNT(DISTINCT c.fecha), 0) AS operaciones_por_dia
FROM dim.calendario c
LEFT JOIN fact.ventas v ON v.fecha = c.fecha
GROUP BY c.dia_semana, c.nombre_dia
ORDER BY c.dia_semana;

-- 6) Primera mirada al cumplimiento por tienda (la formalizamos en la Fase 5)
SELECT t.codigo_tienda, t.nombre_tienda,
       vt.ventas, mt.meta,
       ROUND(100.0 * vt.ventas / mt.meta, 1) AS cumplimiento_pct
FROM dim.tienda t
JOIN (SELECT tienda_id, SUM(monto)      AS ventas FROM fact.ventas     GROUP BY tienda_id) vt
     ON vt.tienda_id = t.tienda_id
JOIN (SELECT tienda_id, SUM(meta_monto) AS meta   FROM fact.meta_tienda GROUP BY tienda_id) mt
     ON mt.tienda_id = t.tienda_id
ORDER BY cumplimiento_pct;


















USE TEX_Sales_Intelligence;
GO

-- INCORRECTO: JOIN directo entre ventas (nivel línea) y metas (nivel tienda-mes)
SELECT
    t.codigo_tienda,
    SUM(f.monto)                      AS ventas,
    SUM(mt.meta_monto)                AS meta_inflada,
    COUNT(f.operacion_id)             AS operaciones_incorrecto,
    COUNT(DISTINCT f.operacion_id)    AS operaciones_correcto
FROM fact.ventas f
JOIN dim.tienda t        ON t.tienda_id = f.tienda_id
JOIN dim.calendario c    ON c.fecha = f.fecha
JOIN fact.meta_tienda mt ON mt.tienda_id = f.tienda_id
                        AND mt.inicio_mes = c.inicio_mes
WHERE c.anio_mes = '2026-08'
GROUP BY t.codigo_tienda
ORDER BY t.codigo_tienda;

-- CORRECTO: la meta real de cada tienda en agosto, para comparar
SELECT t.codigo_tienda, mt.meta_monto AS meta_real
FROM fact.meta_tienda mt
JOIN dim.tienda t ON t.tienda_id = mt.tienda_id
WHERE mt.inicio_mes = '2026-08-01'
ORDER BY t.codigo_tienda;










CREATE OR ALTER VIEW vw.kpi_tienda_mes
AS
WITH ventas_mes AS (
    SELECT
        f.tienda_id,
        c.inicio_mes,
        SUM(f.monto)                   AS ventas,
        SUM(f.cantidad)                AS unidades,
        COUNT(DISTINCT f.operacion_id) AS operaciones,
        COUNT(DISTINCT f.vendedor_id)  AS vendedores_activos
    FROM fact.ventas f
    JOIN dim.calendario c ON c.fecha = f.fecha
    GROUP BY f.tienda_id, c.inicio_mes
)
SELECT
    t.tienda_id,
    t.codigo_tienda,
    t.nombre_tienda,
    t.region,
    t.formato,
    mt.inicio_mes,
    COALESCE(vm.ventas, 0)              AS ventas,
    mt.meta_monto,
    ROUND(100.0 * COALESCE(vm.ventas, 0) / NULLIF(mt.meta_monto, 0), 1)       AS cumplimiento_pct,
    COALESCE(vm.unidades, 0)            AS unidades,
    mt.meta_unidades,
    ROUND(100.0 * COALESCE(vm.unidades, 0) / NULLIF(mt.meta_unidades, 0), 1)  AS cumplimiento_unid_pct,
    COALESCE(vm.operaciones, 0)         AS operaciones,
    ROUND(vm.ventas / NULLIF(vm.operaciones, 0), 2)                           AS ticket_promedio,
    COALESCE(vm.vendedores_activos, 0)  AS vendedores_activos,
    ROUND(vm.ventas / NULLIF(vm.vendedores_activos, 0), 0)                    AS ventas_por_vendedor_activo
FROM fact.meta_tienda mt
JOIN dim.tienda t           ON t.tienda_id = mt.tienda_id
LEFT JOIN ventas_mes vm     ON vm.tienda_id = mt.tienda_id
                           AND vm.inicio_mes = mt.inicio_mes;
GO














SELECT *
FROM vw.kpi_tienda_mes
ORDER BY inicio_mes, cumplimiento_pct;



CREATE OR ALTER VIEW vw.kpi_vendedor_mes
AS
WITH ventas_mes AS (
    SELECT
        f.vendedor_id,
        c.inicio_mes,
        SUM(f.monto)                   AS ventas,
        SUM(f.cantidad)                AS unidades,
        COUNT(DISTINCT f.operacion_id) AS operaciones,
        COUNT(DISTINCT f.fecha)        AS dias_con_venta
    FROM fact.ventas f
    JOIN dim.calendario c ON c.fecha = f.fecha
    GROUP BY f.vendedor_id, c.inicio_mes
)
SELECT
    v.vendedor_id,
    v.codigo_vendedor,
    v.nombre_completo,
    v.cargo,
    t.tienda_id,
    t.codigo_tienda,
    mv.inicio_mes,
    COALESCE(vm.ventas, 0)              AS ventas,
    mv.meta_monto,
    ROUND(100.0 * COALESCE(vm.ventas, 0) / NULLIF(mv.meta_monto, 0), 1)       AS cumplimiento_pct,
    COALESCE(vm.unidades, 0)            AS unidades,
    mv.meta_unidades,
    ROUND(100.0 * COALESCE(vm.unidades, 0) / NULLIF(mv.meta_unidades, 0), 1)  AS cumplimiento_unid_pct,
    COALESCE(vm.operaciones, 0)         AS operaciones,
    ROUND(vm.ventas / NULLIF(vm.operaciones, 0), 2)                           AS ticket_promedio,
    COALESCE(vm.dias_con_venta, 0)      AS dias_con_venta,
    ROUND(vm.ventas / NULLIF(vm.dias_con_venta, 0), 0)                        AS ventas_por_dia_con_venta
FROM fact.meta_vendedor mv
JOIN dim.vendedor v     ON v.vendedor_id = mv.vendedor_id
JOIN dim.tienda t       ON t.tienda_id   = v.tienda_id
LEFT JOIN ventas_mes vm ON vm.vendedor_id = mv.vendedor_id
                       AND vm.inicio_mes  = mv.inicio_mes;
GO










-- 1) Filas: esperamos 45 en tiendas (15 x 3) y 178 en vendedores
SELECT 'kpi_tienda_mes'   AS vista, COUNT(*) AS filas FROM vw.kpi_tienda_mes
UNION ALL
SELECT 'kpi_vendedor_mes',          COUNT(*)          FROM vw.kpi_vendedor_mes;

-- 2) Cuadre de ventas: los tres valores deben ser IGUALES
SELECT
    (SELECT SUM(monto)  FROM fact.ventas)         AS ventas_fact,
    (SELECT SUM(ventas) FROM vw.kpi_tienda_mes)   AS ventas_vista_tienda,
    (SELECT SUM(ventas) FROM vw.kpi_vendedor_mes) AS ventas_vista_vendedor;

-- 3) Cuadre de operaciones: los tres valores deben ser IGUALES
SELECT
    (SELECT COUNT(DISTINCT operacion_id) FROM fact.ventas)  AS operaciones_fact,
    (SELECT SUM(operaciones) FROM vw.kpi_tienda_mes)        AS operaciones_vista_tienda,
    (SELECT SUM(operaciones) FROM vw.kpi_vendedor_mes)      AS operaciones_vista_vendedor;

-- 4) El caso V-028: esperamos septiembre con ventas 0 y cumplimiento 0
SELECT codigo_vendedor, inicio_mes, ventas, meta_monto, cumplimiento_pct, dias_con_venta
FROM vw.kpi_vendedor_mes
WHERE codigo_vendedor = 'V-028'
ORDER BY inicio_mes;

-- 5) Distribución del cumplimiento de tiendas: cuántas por tramo
SELECT
    CASE WHEN cumplimiento_pct < 80  THEN '1. Menos de 80%'
         WHEN cumplimiento_pct < 100 THEN '2. De 80% a 99.9%'
         ELSE                             '3. 100% o más' END AS tramo,
    COUNT(*) AS tienda_meses
FROM vw.kpi_tienda_mes
GROUP BY CASE WHEN cumplimiento_pct < 80  THEN '1. Menos de 80%'
              WHEN cumplimiento_pct < 100 THEN '2. De 80% a 99.9%'
              ELSE                             '3. 100% o más' END
ORDER BY tramo;









USE TEX_Sales_Intelligence;
GO

CREATE OR ALTER VIEW vw.kpi_tienda_dia
AS
WITH ventas_dia AS (
    SELECT
        tienda_id, fecha,
        SUM(monto)                   AS ventas,
        SUM(cantidad)                AS unidades,
        COUNT(DISTINCT operacion_id) AS operaciones,
        COUNT(DISTINCT vendedor_id)  AS vendedores_activos
    FROM fact.ventas
    GROUP BY tienda_id, fecha
),
base AS (
    SELECT
        t.tienda_id, t.codigo_tienda, c.fecha, c.inicio_mes,
        c.nombre_dia, c.es_fin_de_semana,
        COALESCE(vd.ventas, 0)             AS ventas,
        COALESCE(vd.unidades, 0)           AS unidades,
        COALESCE(vd.operaciones, 0)        AS operaciones,
        COALESCE(vd.vendedores_activos, 0) AS vendedores_activos,
        mt.meta_monto
    FROM dim.tienda t
    CROSS JOIN dim.calendario c
    LEFT JOIN ventas_dia vd      ON vd.tienda_id = t.tienda_id AND vd.fecha = c.fecha
    LEFT JOIN fact.meta_tienda mt ON mt.tienda_id = t.tienda_id AND mt.inicio_mes = c.inicio_mes
),
acumulado AS (
    SELECT b.*,
        SUM(b.ventas) OVER (PARTITION BY b.tienda_id, b.inicio_mes
                            ORDER BY b.fecha
                            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS ventas_acum_mes
    FROM base b
)
SELECT
    tienda_id, codigo_tienda, fecha, inicio_mes, nombre_dia, es_fin_de_semana,
    ventas, unidades, operaciones, vendedores_activos,
    ventas_acum_mes,
    meta_monto,
    ROUND(100.0 * ventas_acum_mes / NULLIF(meta_monto, 0), 1)       AS avance_meta_pct,
    ROUND(100.0 * DAY(fecha) / DAY(EOMONTH(fecha)), 1)              AS avance_esperado_pct
FROM acumulado;
GO











CREATE OR ALTER VIEW vw.kpi_tienda_semana
AS
WITH semanas AS (
    SELECT
        DATEADD(DAY, 1 - dia_semana, fecha) AS inicio_semana,
        COUNT(*)                            AS dias_en_periodo
    FROM dim.calendario
    GROUP BY DATEADD(DAY, 1 - dia_semana, fecha)
),
ventas_sem AS (
    SELECT
        f.tienda_id,
        DATEADD(DAY, 1 - c.dia_semana, c.fecha) AS inicio_semana,
        SUM(f.monto)                   AS ventas,
        SUM(f.cantidad)                AS unidades,
        COUNT(DISTINCT f.operacion_id) AS operaciones,
        COUNT(DISTINCT f.vendedor_id)  AS vendedores_activos
    FROM fact.ventas f
    JOIN dim.calendario c ON c.fecha = f.fecha
    GROUP BY f.tienda_id, DATEADD(DAY, 1 - c.dia_semana, c.fecha)
)
SELECT
    t.tienda_id, t.codigo_tienda, s.inicio_semana, s.dias_en_periodo,
    COALESCE(vs.ventas, 0)              AS ventas,
    COALESCE(vs.unidades, 0)            AS unidades,
    COALESCE(vs.operaciones, 0)         AS operaciones,
    COALESCE(vs.vendedores_activos, 0)  AS vendedores_activos,
    ROUND(COALESCE(vs.ventas, 0) / s.dias_en_periodo, 0) AS ventas_por_dia
FROM dim.tienda t
CROSS JOIN semanas s
LEFT JOIN ventas_sem vs ON vs.tienda_id = t.tienda_id AND vs.inicio_semana = s.inicio_semana;
GO









CREATE OR ALTER VIEW vw.variacion_tienda_mes
AS
WITH base AS (
    SELECT
        tienda_id, codigo_tienda, nombre_tienda, inicio_mes, ventas,
        ventas * 1.0 / DAY(EOMONTH(inicio_mes)) AS ventas_por_dia_cal
    FROM vw.kpi_tienda_mes
),
con_anterior AS (
    SELECT b.*,
        LAG(b.ventas)            OVER (PARTITION BY b.tienda_id ORDER BY b.inicio_mes) AS ventas_ant,
        LAG(b.ventas_por_dia_cal) OVER (PARTITION BY b.tienda_id ORDER BY b.inicio_mes) AS ventas_dia_ant
    FROM base b
)
SELECT
    tienda_id, codigo_tienda, nombre_tienda, inicio_mes,
    ventas, ventas_ant,
    ROUND(100.0 * (ventas - ventas_ant) / NULLIF(ventas_ant, 0), 1)                          AS var_pct,
    ROUND(100.0 * (ventas_por_dia_cal - ventas_dia_ant) / NULLIF(ventas_dia_ant, 0), 1)      AS var_pct_por_dia
FROM con_anterior;
GO









CREATE OR ALTER VIEW vw.ranking_vendedor_mes
AS
SELECT
    inicio_mes, vendedor_id, codigo_vendedor, nombre_completo, cargo,
    tienda_id, codigo_tienda,
    ventas, cumplimiento_pct,
    RANK() OVER (PARTITION BY inicio_mes             ORDER BY ventas DESC)           AS rank_ventas,
    RANK() OVER (PARTITION BY inicio_mes             ORDER BY cumplimiento_pct DESC) AS rank_cumplimiento,
    RANK() OVER (PARTITION BY inicio_mes, tienda_id  ORDER BY cumplimiento_pct DESC) AS rank_en_tienda,
    COUNT(*) OVER (PARTITION BY inicio_mes, tienda_id)                                AS vendedores_en_tienda
FROM vw.kpi_vendedor_mes;
GO



CREATE OR ALTER VIEW vw.semaforo_vendedor_mes
AS
SELECT
    vendedor_id, codigo_vendedor, nombre_completo, codigo_tienda, inicio_mes,
    ventas, meta_monto, cumplimiento_pct,
    CASE
        WHEN ventas = 0               THEN 'Sin actividad'
        WHEN cumplimiento_pct >= 100  THEN 'Cumple'
        WHEN cumplimiento_pct >= 85   THEN 'Cerca de la meta'
        WHEN cumplimiento_pct >= 70   THEN 'En riesgo'
        ELSE                               'Crítico'
    END AS estado
FROM vw.kpi_vendedor_mes;
GO







-- Vendedores con cumplimiento < 80% en 2 o más meses (excluyendo meses sin actividad)
SELECT
    codigo_vendedor, nombre_completo, codigo_tienda,
    COUNT(*)                                                    AS meses_con_meta,
    SUM(CASE WHEN cumplimiento_pct < 80 THEN 1 ELSE 0 END)     AS meses_bajo_80,
    ROUND(100.0 * SUM(ventas) / SUM(meta_monto), 1)             AS cumplimiento_trimestre
FROM vw.semaforo_vendedor_mes
WHERE estado <> 'Sin actividad'
GROUP BY codigo_vendedor, nombre_completo, codigo_tienda
HAVING SUM(CASE WHEN cumplimiento_pct < 80 THEN 1 ELSE 0 END) >= 2
ORDER BY cumplimiento_trimestre;

-- Tiendas con cumplimiento < 80% en 2 o más meses
SELECT
    codigo_tienda, nombre_tienda, formato,
    SUM(CASE WHEN cumplimiento_pct < 80 THEN 1 ELSE 0 END)     AS meses_bajo_80,
    ROUND(100.0 * SUM(ventas) / SUM(meta_monto), 1)             AS cumplimiento_trimestre
FROM vw.kpi_tienda_mes
GROUP BY codigo_tienda, nombre_tienda, formato
HAVING SUM(CASE WHEN cumplimiento_pct < 80 THEN 1 ELSE 0 END) >= 2
ORDER BY cumplimiento_trimestre;















WITH base AS (
    SELECT
        codigo_tienda, nombre_tienda, formato, cumplimiento_pct,
        operaciones, vendedores_activos, ticket_promedio,
        operaciones * 1.0 / NULLIF(vendedores_activos, 0) AS ops_por_vendedor,
        SUM(operaciones)        OVER () * 1.0 /
        NULLIF(SUM(vendedores_activos) OVER (), 0)          AS ops_por_vendedor_empresa,
        SUM(ventas)             OVER () * 1.0 /
        NULLIF(SUM(operaciones) OVER (), 0)                 AS ticket_empresa
    FROM vw.kpi_tienda_mes
    WHERE inicio_mes = '2026-09-01'
)
SELECT
    codigo_tienda, nombre_tienda, formato, cumplimiento_pct,
    ROUND(ops_por_vendedor, 1)                                            AS ops_por_vendedor,
    ROUND(100.0 * (ops_por_vendedor / ops_por_vendedor_empresa - 1), 1)   AS dif_volumen_pct,
    ticket_promedio,
    ROUND(100.0 * (ticket_promedio / ticket_empresa - 1), 1)              AS dif_ticket_pct
FROM base
ORDER BY cumplimiento_pct;











-- 1) Filas: esperamos 1380 en la vista diaria (15 tiendas x 92 días) y 210 en la semanal (15 x 14 semanas)
SELECT 'kpi_tienda_dia'    AS vista, COUNT(*) AS filas FROM vw.kpi_tienda_dia
UNION ALL
SELECT 'kpi_tienda_semana',          COUNT(*)          FROM vw.kpi_tienda_semana;

-- 2) Cuadre de ventas: los tres valores deben ser IGUALES
SELECT
    (SELECT SUM(monto)  FROM fact.ventas)            AS ventas_fact,
    (SELECT SUM(ventas) FROM vw.kpi_tienda_dia)      AS ventas_vista_dia,
    (SELECT SUM(ventas) FROM vw.kpi_tienda_semana)   AS ventas_vista_semana;

-- 3) El avance acumulado al último día del mes debe ser IGUAL al cumplimiento mensual: esperamos 0 diferencias
SELECT COUNT(*) AS diferencias
FROM vw.kpi_tienda_dia d
JOIN vw.kpi_tienda_mes m
  ON m.tienda_id = d.tienda_id AND m.inicio_mes = d.inicio_mes
WHERE d.fecha = EOMONTH(d.fecha)
  AND d.avance_meta_pct <> m.cumplimiento_pct;

-- 4) Semanas incompletas: esperamos solo 2 filas distintas con menos de 7 días (2 días y 6 días)
SELECT DISTINCT inicio_semana, dias_en_periodo
FROM vw.kpi_tienda_semana
WHERE dias_en_periodo < 7
ORDER BY inicio_semana;

-- 5) Las dos tiendas con tendencia sembrada: T-010 debe subir y T-008 debe caer
SELECT codigo_tienda, inicio_mes, ventas, var_pct, var_pct_por_dia
FROM vw.variacion_tienda_mes
WHERE codigo_tienda IN ('T-010', 'T-008')
ORDER BY codigo_tienda, inicio_mes;

-- 6) Top 5 de vendedores por ventas en cada mes
SELECT inicio_mes, rank_ventas, codigo_vendedor, nombre_completo, ventas, cumplimiento_pct
FROM vw.ranking_vendedor_mes
WHERE rank_ventas <= 5
ORDER BY inicio_mes, rank_ventas;

-- 7) Distribución del semáforo por mes
SELECT inicio_mes, estado, COUNT(*) AS vendedores
FROM vw.semaforo_vendedor_mes
GROUP BY inicio_mes, estado
ORDER BY inicio_mes, estado;