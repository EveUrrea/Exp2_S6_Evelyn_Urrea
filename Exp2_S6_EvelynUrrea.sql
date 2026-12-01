/* Caso 1: Reportería de Clientes */
ACCEPT p_min_transacciones NUMBER PROMPT 'Ingrese la cantidad minima de transacciones: '

SELECT INITCAP(c.pnombre) || ' ' || INITCAP(c.appaterno) ||
       NVL2(c.apmaterno, ' ' || INITCAP(c.apmaterno), '') AS "Nombre Cliente",
       TO_CHAR(c.numrun, 'FM99G999G999', 'NLS_NUMERIC_CHARACTERS='',.''') ||
       '-' || UPPER(c.dvrun) AS "RUT Cliente",
       UPPER(TO_CHAR(c.fecha_inscripcion, 'MON-YYYY',
                     'NLS_DATE_LANGUAGE=SPANISH')) AS "Fecha Inscripción",
       CASE
           WHEN c.cod_region IN (1, 2, 3, 4, 15) THEN 'Zona Norte'
           WHEN c.cod_region IN (5, 6, 7, 8, 13, 16) THEN 'Zona Centro'
           WHEN c.cod_region IN (9, 10, 11, 12, 14) THEN 'Zona Sur'
           ELSE 'Sin Clasificar'
       END AS "Zona cliente",
       tc.nombre_tipo_cliente AS "Tipo cliente",
       COUNT(tr.nro_transaccion) AS "Transacciones",
       tarj.nro_tarjeta AS "Número tarjeta",
       TO_CHAR(tarj.cupo_compra, 'FM$999G999G999G990',
               'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo compra",
       TO_CHAR(tarj.cupo_disp_compra, 'FM$999G999G999G990',
               'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo disponible",
       NVL(ROUND(tarj.cupo_disp_compra / NULLIF(tarj.cupo_compra, 0) * 100), 0)
           AS "Disponibilidad %"
FROM cliente c
JOIN tarjeta_cliente tarj
  ON tarj.numrun = c.numrun
JOIN tipo_cliente tc
  ON tc.cod_tipo_cliente = c.cod_tipo_cliente
LEFT JOIN transaccion_tarjeta_cliente tr
  ON tr.nro_tarjeta = tarj.nro_tarjeta
 AND tr.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
 AND tr.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
WHERE tarj.nro_tarjeta IN (
          SELECT tr1.nro_tarjeta
          FROM transaccion_tarjeta_cliente tr1
          WHERE tr1.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
            AND tr1.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
          GROUP BY tr1.nro_tarjeta
          HAVING COUNT(*) >= &p_min_transacciones
          INTERSECT
          SELECT tr2.nro_tarjeta
          FROM transaccion_tarjeta_cliente tr2
          JOIN tipo_transaccion_tarjeta ttt
            ON ttt.cod_tptran_tarjeta = tr2.cod_tptran_tarjeta
          WHERE tr2.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
            AND tr2.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
            AND UPPER(ttt.nombre_tptran_tarjeta) IN
                ('AVANCE EN EFECTIVO', 'SÚPER AVANCE EN EFECTIVO',
                 'SUPER AVANCE EN EFECTIVO')
      )
GROUP BY c.pnombre, c.appaterno, c.apmaterno, c.numrun, c.dvrun,
         c.fecha_inscripcion, c.cod_region, tc.nombre_tipo_cliente,
         tarj.nro_tarjeta, tarj.cupo_compra, tarj.cupo_disp_compra
ORDER BY COUNT(tr.nro_transaccion) DESC,
         "Zona cliente" ASC,
         "Nombre Cliente" ASC;

/* Caso 2: Resumen anual de compras y avances.
   Se limpia el resumen antes de volver a cargarlo, evitando duplicados
   si el proceso se ejecuta más de una vez. */
DELETE FROM resumen_compra_avance_puntos;

INSERT INTO resumen_compra_avance_puntos
       (run_cliente, nombre_cliente, monto_compras_avances,
        categorizacion_cliente, puntos)
SELECT TO_CHAR(c.numrun, 'FM99G999G999',
               'NLS_NUMERIC_CHARACTERS='',.''') || '-' || LOWER(c.dvrun)
           AS run_cliente,
       INITCAP(REGEXP_REPLACE(
           TRIM(c.pnombre || ' ' || c.snombre || ' ' ||
                c.appaterno || ' ' || c.apmaterno),
           ' +', ' ')) AS nombre_cliente,
       TO_CHAR(NVL(SUM(
           CASE
               WHEN UPPER(tt.nombre_tptran_tarjeta) IN
                    ('COMPRAS TIENDAS RETAIL O ASOCIADAS', 'AVANCE EN EFECTIVO')
               THEN NVL(tr.monto_total_transaccion, 0)
               ELSE 0
           END), 0),
           'FM$999G999G999G990',
           'NLS_NUMERIC_CHARACTERS='',.''') AS monto_compras_avances,
       CASE
           WHEN NVL(SUM(CASE
                    WHEN UPPER(tt.nombre_tptran_tarjeta) IN
                         ('COMPRAS TIENDAS RETAIL O ASOCIADAS', 'AVANCE EN EFECTIVO')
                    THEN NVL(tr.monto_total_transaccion, 0)
                    ELSE 0
                END), 0) < 100000 THEN 'SIN CATEGORIA'
           WHEN NVL(SUM(CASE
                    WHEN UPPER(tt.nombre_tptran_tarjeta) IN
                         ('COMPRAS TIENDAS RETAIL O ASOCIADAS', 'AVANCE EN EFECTIVO')
                    THEN NVL(tr.monto_total_transaccion, 0)
                    ELSE 0
                END), 0) <= 1000000 THEN 'BRONCE'
           WHEN NVL(SUM(CASE
                    WHEN UPPER(tt.nombre_tptran_tarjeta) IN
                         ('COMPRAS TIENDAS RETAIL O ASOCIADAS', 'AVANCE EN EFECTIVO')
                    THEN NVL(tr.monto_total_transaccion, 0)
                    ELSE 0
                END), 0) <= 4000000 THEN 'PLATA'
           WHEN NVL(SUM(CASE
                    WHEN UPPER(tt.nombre_tptran_tarjeta) IN
                         ('COMPRAS TIENDAS RETAIL O ASOCIADAS', 'AVANCE EN EFECTIVO')
                    THEN NVL(tr.monto_total_transaccion, 0)
                    ELSE 0
                END), 0) <= 8000000 THEN 'SILVER'
           WHEN NVL(SUM(CASE
                    WHEN UPPER(tt.nombre_tptran_tarjeta) IN
                         ('COMPRAS TIENDAS RETAIL O ASOCIADAS', 'AVANCE EN EFECTIVO')
                    THEN NVL(tr.monto_total_transaccion, 0)
                    ELSE 0
                END), 0) <= 15000000 THEN 'GOLD'
           ELSE 'PLATINUM'
       END AS categorizacion_cliente,
       0 AS puntos
FROM cliente c
JOIN tarjeta_cliente tarj
  ON tarj.numrun = c.numrun
LEFT JOIN transaccion_tarjeta_cliente tr
  ON tr.nro_tarjeta = tarj.nro_tarjeta
 AND tr.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
 AND tr.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
LEFT JOIN tipo_transaccion_tarjeta tt
  ON tt.cod_tptran_tarjeta = tr.cod_tptran_tarjeta
WHERE c.fecha_inscripcion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -120)
  AND c.fecha_inscripcion < TRUNC(SYSDATE, 'YYYY')
GROUP BY c.numrun, c.dvrun, c.pnombre, c.snombre,
         c.appaterno, c.apmaterno;

/* Verificación solicitada: resumen ordenado por nombre. */
SELECT run_cliente,
       nombre_cliente,
       monto_compras_avances,
       categorizacion_cliente,
       puntos
FROM resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;

/* Caso 3: Actualización de puntos de fidelización. */
UPDATE resumen_compra_avance_puntos s
SET puntos = (
    SELECT ROUND(NVL(SUM(tr.monto_total_transaccion), 0) / 10000 * 250)
    FROM cliente c
    JOIN tarjeta_cliente tarj
      ON tarj.numrun = c.numrun
    JOIN transaccion_tarjeta_cliente tr
      ON tr.nro_tarjeta = tarj.nro_tarjeta
    JOIN tipo_transaccion_tarjeta tt
      ON tt.cod_tptran_tarjeta = tr.cod_tptran_tarjeta
    WHERE REPLACE(s.run_cliente, '.', '') =
          TO_CHAR(c.numrun) || '-' || LOWER(c.dvrun)
      AND tr.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
      AND tr.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
      AND UPPER(tt.nombre_tptran_tarjeta) IN
          ('COMPRAS TIENDAS RETAIL O ASOCIADAS', 'AVANCE EN EFECTIVO')
)
WHERE UPPER(s.categorizacion_cliente) <> 'SIN CATEGORIA'
  AND EXISTS (
      SELECT 1
      FROM cliente c
      JOIN tarjeta_cliente tarj
        ON tarj.numrun = c.numrun
      WHERE REPLACE(s.run_cliente, '.', '') =
            TO_CHAR(c.numrun) || '-' || LOWER(c.dvrun)
        AND tarj.cupo_compra >= 1000000
  );

COMMIT;

/* Resultado final luego de actualizar los puntos. */
SELECT run_cliente,
       nombre_cliente,
       monto_compras_avances,
       categorizacion_cliente,
       puntos
FROM resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;
