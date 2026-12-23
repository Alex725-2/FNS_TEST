-- PostgreSQL. Последнее неудалённое дело о банкротстве по каждому ИНН.
-- Входной список SPIS_INN уже загружен. ИНН и коды инспекций остаются текстом.
WITH requested AS (
    SELECT DISTINCT inn
    FROM spis_inn
),
-- Правило 1. Учитываем российские и иностранные организации, а также физлиц.
-- UNION исключает повторы пар (inn, id_entity), сохраняя разные лица одного ИНН.
-- В следующем блоке соединяем каждое лицо со всеми его записями TAXPAYER.
persons AS (
    SELECT r.inn, e.id_entity
    FROM requested AS r
    JOIN wt_ul AS u ON u.inn = r.inn
    JOIN wt_entity_egrn AS e ON e.id = u.entity_egrn_id

    UNION

    SELECT r.inn, i.id_entity
    FROM requested AS r
    JOIN wt_io AS i ON i.inn = r.inn

    UNION

    SELECT r.inn, f.id_entity
    FROM requested AS r
    JOIN wt_fl AS f ON f.inn = r.inn
),
latest_case AS (
    -- Правило 2. До выбора последнего дела исключаем все строки с датой удаления.
    -- Состояние дела не ограничиваем. Прекращённое дело может попасть в результат.
    --
    -- Правило 3. Для каждого ИНН сортируем оставшиеся дела по убыванию ID.
    -- DISTINCT ON сохраняет первую строку группы, то есть дело с максимальным ID.
    -- Код инспекции берём из этого же дела (DEBTOR_FILE).
    SELECT DISTINCT ON (p.inn)
           p.inn,
           d.tax_unit_code,
           d.state,
           d.id
    FROM persons AS p
    JOIN taxpayer AS t ON t.egrn_tp_id = p.id_entity
    JOIN debtor_file AS d ON d.taxpayer_id = t.id
    WHERE d.drop_date IS NULL
    ORDER BY p.inn, d.id DESC
)
-- Правило 4. Внутренние соединения и фильтр выше исключают ИНН без подходящих дел.
-- LEFT JOIN сохраняет дело и его код, даже если в справочнике нет такого кода
-- или название не заполнено. В обоих случаях NAME будет NULL.
SELECT c.inn, c.tax_unit_code, c.state, c.id, s.name
FROM latest_case AS c
LEFT JOIN v_file_state AS s ON s.id = c.state
ORDER BY c.inn;
