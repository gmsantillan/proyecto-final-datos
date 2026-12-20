-- Controles escritos ANTES de generar la tubería. Cada consulta devuelve una columna "ok".
-- C1. Totales: lo publicado por SENESCYT (hoja 1 de cada archivo) = plata = oro, por periodo
SELECT p.periodo, p.total AS publicado, s.total AS plata, o.total AS oro,
       (p.total = s.total AND s.total = o.total) AS ok
FROM publicado p
LEFT JOIN (SELECT periodo, sum(matriculas)::BIGINT total FROM plata_matricula GROUP BY 1) s USING (periodo)
LEFT JOIN (SELECT d.periodo, sum(f.matriculas)::BIGINT total FROM fact_matricula f
           JOIN dim_periodo d USING (periodo_sk) GROUP BY 1) o USING (periodo)
ORDER BY p.periodo;
-- C2. Conciliación de fuentes: ninguna provincia de SENESCYT sin código INEC
SELECT count(*) FILTER (codigo_provincia IS NULL) AS filas_huerfanas,
       coalesce(sum(matriculas) FILTER (codigo_provincia IS NULL), 0)::BIGINT AS matriculas_huerfanas,
       count(DISTINCT codigo_provincia) AS provincias, filas_huerfanas = 0 AS ok
FROM plata_matricula;
-- C3. Grano único en la tabla de hechos
SELECT count(*) AS filas,
       count(DISTINCT (periodo_sk, provincia_sk, institucion_sk, carrera_sk, perfil_sk)) AS claves,
       filas = claves AS ok
FROM fact_matricula;
-- C4. SCD2: una sola versión vigente por institución y rangos sin cruces
WITH x AS (SELECT count(*) AS cruces FROM dim_institucion a JOIN dim_institucion b
             ON a.clave_institucion = b.clave_institucion AND a.institucion_sk < b.institucion_sk
            AND a.valido_desde <= b.valido_hasta AND b.valido_desde <= a.valido_hasta),
     v AS (SELECT count(DISTINCT clave_institucion) AS instituciones, count(*) AS versiones,
                  count(*) FILTER (vigente) AS vigentes FROM dim_institucion)
SELECT instituciones, versiones, vigentes, cruces, instituciones = vigentes AND cruces = 0 AS ok FROM v, x;
-- C5. INEC: la suma de edades simples iguala el total provincial publicado
SELECT count(*) AS combinaciones, count(*) FILTER (suma_edades <> total_publicado) AS descuadres,
       descuadres = 0 AS ok
FROM (SELECT codigo_provincia, anio, sexo,
             sum(poblacion) FILTER (edad <> 'Total') AS suma_edades,
             max(poblacion) FILTER (edad = 'Total') AS total_publicado
      FROM plata_poblacion GROUP BY ALL);
