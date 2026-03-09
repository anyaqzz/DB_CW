-- ============================================
-- КРАТКАЯ ДЕМОНСТРАЦИЯ ВСЕХ 4 ПРЕДСТАВЛЕНИЙ
-- ============================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET VERIFY OFF;

BEGIN
    DBMS_OUTPUT.PUT_LINE('👁️  ДЕМОНСТРАЦИЯ 4 СОЗДАННЫХ ПРЕДСТАВЛЕНИЙ');
    DBMS_OUTPUT.PUT_LINE('============================================');
END;
/

-- 1. VW_BOOKS - книги с авторами и жанрами
DECLARE
    v_count NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE(chr(10) || '1. 📚 VW_BOOKS');
    DBMS_OUTPUT.PUT_LINE('   Полная информация о книгах в одном месте');
    
    SELECT COUNT(*) INTO v_count FROM vw_books;
    DBMS_OUTPUT.PUT_LINE('   Книг в каталоге: ' || v_count);
    
    -- Пример данных
    FOR r IN (
        SELECT title, author_name, price, stock_qty 
        FROM vw_books 
        WHERE ROWNUM <= 2
    ) 
    LOOP
        DBMS_OUTPUT.PUT_LINE('   • ' || r.title || ' - ' || r.author_name || 
                           ' (' || r.price || ' руб., ' || r.stock_qty || ' шт)');
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('   ✅ Преимущество: Не нужно делать JOIN каждый раз');
END;
/

-- 2. VW_ORDERS - детализация заказов
DECLARE
    v_total_amount NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE(chr(10) || '2. 🛒 VW_ORDERS');
    DBMS_OUTPUT.PUT_LINE('   Заказы с позициями и автоматическим расчетом сумм');
    
    SELECT SUM(item_total) INTO v_total_amount FROM vw_orders;
    DBMS_OUTPUT.PUT_LINE('   Общая сумма всех заказов: ' || 
                       NVL(TO_CHAR(v_total_amount, '999,999.99'), '0.00') || ' руб.');
    
    -- Пример последнего заказа
    FOR r IN (
        SELECT DISTINCT order_id, status, created_at
        FROM vw_orders 
        ORDER BY created_at DESC 
        FETCH FIRST 1 ROWS ONLY
    ) 
    LOOP
        DBMS_OUTPUT.PUT_LINE('   Последний заказ #' || r.order_id || 
                           ': ' || r.status || ', ' || TO_CHAR(r.created_at, 'DD.MM.YYYY'));
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('   ✅ Преимущество: Уже посчитаны суммы позиций (item_total)');
END;
/

-- 3. VW_USERS - пользователи с читаемым статусом
DECLARE
    v_active_users NUMBER;
    v_admins NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE(chr(10) || '3. 👥 VW_USERS');
    DBMS_OUTPUT.PUT_LINE('   Пользователи с понятным статусом вместо Y/N');
    
    SELECT COUNT(*) INTO v_active_users FROM vw_users WHERE status = 'Активен';
    SELECT COUNT(*) INTO v_admins FROM vw_users WHERE role_name = 'ADMIN';
    
    DBMS_OUTPUT.PUT_LINE('   Активных пользователей: ' || v_active_users);
    DBMS_OUTPUT.PUT_LINE('   Администраторов: ' || v_admins);
    
    -- Пример пользователей
    FOR r IN (
        SELECT login, full_name, role_name, status 
        FROM vw_users 
        WHERE ROWNUM <= 2
    ) 
    LOOP
        DBMS_OUTPUT.PUT_LINE('   • ' || r.login || ' (' || r.full_name || 
                           ') - ' || r.role_name || ', ' || r.status);
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('   ✅ Преимущество: Человеко-читаемый статус');
END;
/

-- 4. VW_ANALYTICS - аналитика пользователей
DECLARE
    v_avg_order_sum NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE(chr(10) || '4. 📈 VW_ANALYTICS');
    DBMS_OUTPUT.PUT_LINE('   Аналитика: заказы, средний чек, популярные жанры');
    
    SELECT AVG(avg_order_sum) INTO v_avg_order_sum 
    FROM vw_analytics 
    WHERE avg_order_sum IS NOT NULL;
    
    DBMS_OUTPUT.PUT_LINE('   Средний чек по всем пользователям: ' || 
                       NVL(TO_CHAR(v_avg_order_sum, '999,999.99'), '0.00') || ' руб.');
    
    -- Пример самого активного пользователя
    FOR r IN (
        SELECT login, orders_count, avg_order_sum, popular_genre
        FROM vw_analytics 
        WHERE orders_count > 0
        ORDER BY orders_count DESC 
        FETCH FIRST 1 ROWS ONLY
    ) 
    LOOP
        DBMS_OUTPUT.PUT_LINE('   Самый активный: ' || r.login || 
                           ' - ' || r.orders_count || ' заказов, ' ||
                           'средний чек: ' || TO_CHAR(r.avg_order_sum, '999,999.99') || ' руб.');
        DBMS_OUTPUT.PUT_LINE('   Любимый жанр: ' || NVL(r.popular_genre, 'Не определен'));
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('   ✅ Преимущество: Готовая аналитика без сложных запросов');
END;
/

-- ИТОГИ
BEGIN
    DBMS_OUTPUT.PUT_LINE(chr(10) || '🎯 ИТОГИ ПО ПРЕДСТАВЛЕНИЯМ');
    DBMS_OUTPUT.PUT_LINE('============================================');
    
    DBMS_OUTPUT.PUT_LINE('✅ СОЗДАНО 4 ПРЕДСТАВЛЕНИЯ:');
    DBMS_OUTPUT.PUT_LINE('   1. 📚 VW_BOOKS - упрощенный доступ к книгам');
    DBMS_OUTPUT.PUT_LINE('   2. 🛒 VW_ORDERS - детализация заказов');
    DBMS_OUTPUT.PUT_LINE('   3. 👥 VW_USERS - читаемые статусы пользователей');
    DBMS_OUTPUT.PUT_LINE('   4. 📈 VW_ANALYTICS - готовая аналитика');
    
    DBMS_OUTPUT.PUT_LINE(chr(10) || '🎯 КЛЮЧЕВЫЕ ПРЕИМУЩЕСТВА:');
    DBMS_OUTPUT.PUT_LINE('   • Упрощение сложных запросов');
    DBMS_OUTPUT.PUT_LINE('   • Повторное использование логики');
    DBMS_OUTPUT.PUT_LINE('   • Безопасность (контроль доступа)');
    DBMS_OUTPUT.PUT_LINE('   • Производительность');
    
    DBMS_OUTPUT.PUT_LINE(chr(10) || '🏁 ДЕМОНСТРАЦИЯ ЗАВЕРШЕНА!');
END;
/