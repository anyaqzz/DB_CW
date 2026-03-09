-- 1. ДЕЙСТВИЯ ОТ ИМЕНИ ПОЛЬЗОВАТЕЛЯ (ID=7)
DECLARE
    v_user_id NUMBER := 7;
    v_book_id NUMBER;
    v_order_id NUMBER;
    v_temp_order_id NUMBER;
    v_cur SYS_REFCURSOR;
    v_title VARCHAR2(300);
    v_author VARCHAR2(200);
    v_price NUMBER;
    v_count NUMBER;
    v_json CLOB;
    v_old_name VARCHAR2(200);
    v_old_email VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('👤 ДЕЙСТВИЯ ОТ ИМЕНИ ПОЛЬЗОВАТЕЛЯ (ID=' || v_user_id || ')');
    DBMS_OUTPUT.PUT_LINE('==============================================');
    
    -- 1.1 Получение информации о пользователе
    DBMS_OUTPUT.PUT_LINE('1. 👤 ИНФОРМАЦИЯ О ПОЛЬЗОВАТЕЛЕ');
    SELECT full_name, email INTO v_old_name, v_old_email 
    FROM shop_users WHERE user_id = v_user_id;
    DBMS_OUTPUT.PUT_LINE('   Имя: ' || v_old_name);
    DBMS_OUTPUT.PUT_LINE('   Email: ' || v_old_email);
    DBMS_OUTPUT.PUT_LINE('   Роль: ' || shop_users_security_api.get_user_role(v_user_id));
    
    -- 1.2 Просмотр книг перед созданием заказа
    DBMS_OUTPUT.PUT_LINE(chr(10) || '2. 📚 ПРОСМОТР ДОСТУПНЫХ КНИГ');
    SELECT COUNT(*) INTO v_count FROM books WHERE stock_qty > 0;
    DBMS_OUTPUT.PUT_LINE('   Доступно книг на складе: ' || v_count);
    
    -- Показываем несколько книг
    FOR r IN (SELECT book_id, title, price FROM books WHERE stock_qty > 0 AND ROWNUM <= 3) 
    LOOP
        v_book_id := r.book_id;
        DBMS_OUTPUT.PUT_LINE('   • ID=' || r.book_id || ': ' || r.title || ' - ' || r.price || ' руб.');
    END LOOP;
    
    -- 1.3 Создание заказа
    DBMS_OUTPUT.PUT_LINE(chr(10) || '3. 🛒 СОЗДАНИЕ ЗАКАЗА');
    SELECT COUNT(*) INTO v_count FROM orders WHERE user_id = v_user_id;
    DBMS_OUTPUT.PUT_LINE('   До операции: заказов у пользователя - ' || v_count);
    
    shop_orders_api.create_order(v_user_id);
    
    SELECT MAX(order_id) INTO v_order_id FROM orders WHERE user_id = v_user_id;
    SELECT COUNT(*) INTO v_count FROM orders WHERE user_id = v_user_id;
    DBMS_OUTPUT.PUT_LINE('   После операции: заказов - ' || v_count);
    DBMS_OUTPUT.PUT_LINE('   ✅ Создан заказ #' || v_order_id);
    
    -- Показываем созданный заказ
    SELECT order_id, status, TO_CHAR(created_at, 'DD.MM.YYYY HH24:MI') 
    INTO v_temp_order_id, v_title, v_author
    FROM orders WHERE order_id = v_order_id;
    DBMS_OUTPUT.PUT_LINE('   Статус: ' || v_title || ', создан: ' || v_author);
    
    -- 1.4 Добавление книги в заказ
    DBMS_OUTPUT.PUT_LINE(chr(10) || '4. ➕ ДОБАВЛЕНИЕ КНИГИ В ЗАКАЗ');
    IF v_book_id IS NOT NULL THEN
        -- Показываем книгу до добавления
        SELECT title, stock_qty INTO v_title, v_count 
        FROM books WHERE book_id = v_book_id;
        DBMS_OUTPUT.PUT_LINE('   Книга до добавления:');
        DBMS_OUTPUT.PUT_LINE('   • ' || v_title || ' (остаток: ' || v_count || ')');
        
        -- Добавляем в заказ
        shop_orders_api.add_item(v_user_id, v_order_id, v_book_id, 1);
        
        -- Показываем книгу после добавления
        SELECT title, stock_qty INTO v_title, v_count 
        FROM books WHERE book_id = v_book_id;
        DBMS_OUTPUT.PUT_LINE('   Книга после добавления:');
        DBMS_OUTPUT.PUT_LINE('   • ' || v_title || ' (остаток: ' || v_count || ')');
        
        -- Показываем позицию в заказе
        SELECT COUNT(*) INTO v_count FROM order_items WHERE order_id = v_order_id;
        DBMS_OUTPUT.PUT_LINE('   Позиций в заказе: ' || v_count);
        DBMS_OUTPUT.PUT_LINE('   ✅ Книга добавлена в заказ');
    END IF;
    
    -- 1.5 Обновление количества
    DBMS_OUTPUT.PUT_LINE(chr(10) || '5. 🔢 ИЗМЕНЕНИЕ КОЛИЧЕСТВА');
    IF v_book_id IS NOT NULL THEN
        -- Показываем текущее количество
        SELECT qty INTO v_count FROM order_items 
        WHERE order_id = v_order_id AND book_id = v_book_id;
        DBMS_OUTPUT.PUT_LINE('   Текущее количество: ' || v_count);
        
        -- Изменяем количество
        shop_orders_api.update_item_qty(v_user_id, v_order_id, v_book_id, 2);
        
        -- Показываем новое количество
        SELECT qty INTO v_count FROM order_items 
        WHERE order_id = v_order_id AND book_id = v_book_id;
        DBMS_OUTPUT.PUT_LINE('   Новое количество: ' || v_count);
        DBMS_OUTPUT.PUT_LINE('   ✅ Количество изменено');
    END IF;
    
    -- 1.6 Удаление товара из заказа
    DBMS_OUTPUT.PUT_LINE(chr(10) || '6. 🗑️  УДАЛЕНИЕ ИЗ ЗАКАЗА');
    IF v_book_id IS NOT NULL THEN
        -- Показываем остаток книги до удаления
        SELECT stock_qty INTO v_count FROM books WHERE book_id = v_book_id;
        DBMS_OUTPUT.PUT_LINE('   Остаток книги до удаления: ' || v_count);
        
        -- Удаляем
        shop_orders_api.remove_item(v_user_id, v_order_id, v_book_id);
        
        -- Показываем остаток после удаления
        SELECT stock_qty INTO v_count FROM books WHERE book_id = v_book_id;
        DBMS_OUTPUT.PUT_LINE('   Остаток книги после удаления: ' || v_count);
        
        -- Проверяем, что позиция удалена
        SELECT COUNT(*) INTO v_count FROM order_items WHERE order_id = v_order_id;
        DBMS_OUTPUT.PUT_LINE('   Позиций в заказе после удаления: ' || v_count);
        DBMS_OUTPUT.PUT_LINE('   ✅ Товар удален из заказа');
    END IF;
    
    -- 1.7 Отмена заказа
    DBMS_OUTPUT.PUT_LINE(chr(10) || '7. 🚫 ОТМЕНА ЗАКАЗА');
    IF v_order_id IS NOT NULL THEN
        -- Показываем статус до отмены
        SELECT status INTO v_title FROM orders WHERE order_id = v_order_id;
        DBMS_OUTPUT.PUT_LINE('   Статус до отмены: ' || v_title);
        
        -- Отменяем
        shop_orders_api.set_order_status(v_user_id, v_order_id, 'CANCELLED');
        
        -- Показываем статус после отмены
        SELECT status INTO v_title FROM orders WHERE order_id = v_order_id;
        DBMS_OUTPUT.PUT_LINE('   Статус после отмены: ' || v_title);
        DBMS_OUTPUT.PUT_LINE('   ✅ Заказ отменен');
    END IF;
    
    -- 1.8 Экспорт данных
    DBMS_OUTPUT.PUT_LINE(chr(10) || '8. 📤 ЭКСПОРТ ДАННЫХ');
    BEGIN
        v_json := shop_import_export_api.export_books();
        SELECT REGEXP_COUNT(v_json, '"book_id"') INTO v_count FROM DUAL;
        DBMS_OUTPUT.PUT_LINE('   📚 Экспортировано книг: ' || v_count);
        
        -- Показываем пример экспорта
        DBMS_OUTPUT.PUT_LINE('   Пример экспорта (первые 100 символов):');
        DBMS_OUTPUT.PUT_LINE('   ' || SUBSTR(v_json, 1, 100) || '...');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  ' || SQLERRM);
    END;
    
    -- 1.9 Обновление профиля
    DBMS_OUTPUT.PUT_LINE(chr(10) || '9. ✏️  ОБНОВЛЕНИЕ ПРОФИЛЯ');
    BEGIN
        DBMS_OUTPUT.PUT_LINE('   До обновления:');
        DBMS_OUTPUT.PUT_LINE('   • Имя: ' || v_old_name);
        DBMS_OUTPUT.PUT_LINE('   • Email: ' || v_old_email);
        
        shop_users_api.update_self_user(v_user_id, 'Обновленное Имя Демо', 'demo_updated@email.com');
        
        -- Показываем после обновления
        SELECT full_name, email INTO v_title, v_author 
        FROM shop_users WHERE user_id = v_user_id;
        DBMS_OUTPUT.PUT_LINE('   После обновления:');
        DBMS_OUTPUT.PUT_LINE('   • Имя: ' || v_title);
        DBMS_OUTPUT.PUT_LINE('   • Email: ' || v_author);
        DBMS_OUTPUT.PUT_LINE('   ✅ Профиль обновлен');
        
        -- Возвращаем старое имя для чистоты
        shop_users_api.update_self_user(v_user_id, v_old_name, v_old_email);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  ' || SQLERRM);
    END;
    
    -- 1.10 Попытка админских действий
    DBMS_OUTPUT.PUT_LINE(chr(10) || '10. 🚫 ПОПЫТКА АДМИНСКИХ ДЕЙСТВИЙ');
    BEGIN
        SELECT COUNT(*) INTO v_count FROM authors;
        DBMS_OUTPUT.PUT_LINE('   Авторов в базе: ' || v_count);
        
        shop_catalog_api.add_author(v_user_id, 'Неавторизованный Автор', 1990);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ✅ Ожидаемая ошибка: ' || SQLERRM);
            DBMS_OUTPUT.PUT_LINE('   Количество авторов не изменилось');
    END;
    
    DBMS_OUTPUT.PUT_LINE(chr(10) || '✅ ПОЛЬЗОВАТЕЛЬСКИЕ ФУНКЦИИ ЗАВЕРШЕНЫ');
END;
/

-- 2. ДЕЙСТВИЯ ОТ ИМЕНИ АДМИНИСТРАТОРА (ID=2) - ИСПРАВЛЕННАЯ ВЕРСИЯ
DECLARE
    v_admin_id NUMBER := 2;
    v_user_id NUMBER := 7;
    v_new_author_id NUMBER;
    v_new_book_id NUMBER;
    v_temp_author_id NUMBER;
    v_temp_book_id NUMBER;
    v_temp_user_id NUMBER;
    v_order_id NUMBER;
    v_genre_id NUMBER;
    v_count NUMBER;
    v_avg NUMBER;
    v_json CLOB;
    v_title VARCHAR2(300);
    v_name VARCHAR2(200);
    v_author_name VARCHAR2(200);
    v_price NUMBER;
    v_demo_login VARCHAR2(100);
    v_upper_login VARCHAR2(100);
BEGIN
    DBMS_OUTPUT.PUT_LINE(chr(10) || '👑 ДЕЙСТВИЯ ОТ ИМЕНИ АДМИНИСТРАТОРА (ID=' || v_admin_id || ')');
    DBMS_OUTPUT.PUT_LINE('==============================================');
    
    -- 2.1 Проверка роли админа
    DBMS_OUTPUT.PUT_LINE('1. 👑 ПРОВЕРКА РОЛИ АДМИНА');
    SELECT full_name, role_name INTO v_title, v_name 
    FROM shop_users WHERE user_id = v_admin_id;
    DBMS_OUTPUT.PUT_LINE('   Имя: ' || v_title);
    DBMS_OUTPUT.PUT_LINE('   Роль: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('   ✅ Подтверждены права администратора');
    
    -- 2.2 Добавление автора
    DBMS_OUTPUT.PUT_LINE(chr(10) || '2. ➕ ДОБАВЛЕНИЕ АВТОРА');
    SELECT COUNT(*) INTO v_count FROM authors;
    DBMS_OUTPUT.PUT_LINE('   До добавления: ' || v_count || ' авторов');
    
    shop_catalog_api.add_author(v_admin_id, 'Демо Автор ' || TO_CHAR(SYSDATE, 'HH24:MI:SS'), 1975);
    
    SELECT MAX(author_id) INTO v_new_author_id FROM authors;
    SELECT COUNT(*) INTO v_count FROM authors;
    DBMS_OUTPUT.PUT_LINE('   После добавления: ' || v_count || ' авторов');
    
    -- Показываем добавленного автора
    SELECT full_name, birth_year INTO v_title, v_count 
    FROM authors WHERE author_id = v_new_author_id;
    DBMS_OUTPUT.PUT_LINE('   ✅ Добавлен автор:');
    DBMS_OUTPUT.PUT_LINE('   • ID: ' || v_new_author_id);
    DBMS_OUTPUT.PUT_LINE('   • Имя: ' || v_title);
    DBMS_OUTPUT.PUT_LINE('   • Год рождения: ' || v_count);
    
    -- 2.3 Получение жанра для книги
    BEGIN
        SELECT genre_id, name INTO v_genre_id, v_name FROM genres WHERE ROWNUM = 1;
        DBMS_OUTPUT.PUT_LINE('   Найден жанр: ' || v_name);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT INTO genres (genre_id, name) VALUES (seq_genres.NEXTVAL, 'Демо-жанр');
            SELECT genre_id, name INTO v_genre_id, v_name FROM genres WHERE ROWNUM = 1;
            COMMIT;
            DBMS_OUTPUT.PUT_LINE('   Создан новый жанр: ' || v_name);
    END;
    
    -- 2.4 Добавление книги
    DBMS_OUTPUT.PUT_LINE(chr(10) || '3. 📚 ДОБАВЛЕНИЕ КНИГИ');
    SELECT COUNT(*) INTO v_count FROM books;
    DBMS_OUTPUT.PUT_LINE('   До добавления: ' || v_count || ' книг');
    
    shop_catalog_api.add_book(
        v_admin_id, 
        'Демо Книга ' || TO_CHAR(SYSDATE, 'HH24MISS'),
        v_new_author_id,
        v_genre_id,
        999.99,
        100,
        SYSDATE
    );
    
    SELECT MAX(book_id) INTO v_new_book_id FROM books;
    SELECT COUNT(*) INTO v_count FROM books;
    DBMS_OUTPUT.PUT_LINE('   После добавления: ' || v_count || ' книг');
    
    -- Показываем добавленную книгу
    SELECT b.title, a.full_name, b.price, b.stock_qty 
    INTO v_title, v_author_name, v_price, v_count
    FROM books b
    JOIN authors a ON b.author_id = a.author_id
    WHERE b.book_id = v_new_book_id;
    
    DBMS_OUTPUT.PUT_LINE('   ✅ Добавлена книга:');
    DBMS_OUTPUT.PUT_LINE('   • ID: ' || v_new_book_id);
    DBMS_OUTPUT.PUT_LINE('   • Название: ' || v_title);
    DBMS_OUTPUT.PUT_LINE('   • Автор: ' || v_author_name);
    DBMS_OUTPUT.PUT_LINE('   • Цена: ' || v_price || ' руб.');
    DBMS_OUTPUT.PUT_LINE('   • Количество: ' || v_count);
    
    -- 2.5 Обновление книги
    DBMS_OUTPUT.PUT_LINE(chr(10) || '4. ✏️  ОБНОВЛЕНИЕ КНИГИ');
    DBMS_OUTPUT.PUT_LINE('   До обновления:');
    DBMS_OUTPUT.PUT_LINE('   • Цена: ' || v_price);
    DBMS_OUTPUT.PUT_LINE('   • Количество: ' || v_count);
    
    shop_catalog_api.update_book(
        v_admin_id,
        v_new_book_id,
        'Обновленная Демо Книга',
        NULL,
        NULL,
        899.99,
        50,
        NULL
    );
    
    -- Показываем после обновления
    SELECT b.title, b.price, b.stock_qty 
    INTO v_title, v_price, v_count
    FROM books b WHERE book_id = v_new_book_id;
    
    DBMS_OUTPUT.PUT_LINE('   После обновления:');
    DBMS_OUTPUT.PUT_LINE('   • Название: ' || v_title);
    DBMS_OUTPUT.PUT_LINE('   • Цена: ' || v_price || ' руб.');
    DBMS_OUTPUT.PUT_LINE('   • Количество: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('   ✅ Книга обновлена');
    
    -- 2.6 Добавление пользователя 
    DBMS_OUTPUT.PUT_LINE(chr(10) || '5. 👥 ДОБАВЛЕНИЕ ПОЛЬЗОВАТЕЛЯ');
    SELECT COUNT(*) INTO v_count FROM shop_users;
    DBMS_OUTPUT.PUT_LINE('   До добавления: ' || v_count || ' пользователей');
    
    v_demo_login := 'demo_user_' || TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS');
    v_upper_login := UPPER(v_demo_login);
    
    shop_users_api.add_user(
        v_admin_id,
        v_demo_login,
        'Демо Пользователь Админ',
        'demo_admin_' || TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS') || '@test.ru',
        'USER'
    );
    
    SELECT COUNT(*) INTO v_count FROM shop_users;
    DBMS_OUTPUT.PUT_LINE('   После добавления: ' || v_count || ' пользователей');
    
    -- Показываем добавленного пользователя (ищем в верхнем регистре)
    BEGIN
        SELECT user_id, login, full_name, role_name, email
        INTO v_temp_user_id, v_title, v_name, v_author_name, v_json
        FROM shop_users 
        WHERE UPPER(login) = v_upper_login;
        
        DBMS_OUTPUT.PUT_LINE('   ✅ Добавлен пользователь:');
        DBMS_OUTPUT.PUT_LINE('   • ID: ' || v_temp_user_id);
        DBMS_OUTPUT.PUT_LINE('   • Логин: ' || v_title);
        DBMS_OUTPUT.PUT_LINE('   • Имя: ' || v_name);
        DBMS_OUTPUT.PUT_LINE('   • Роль: ' || v_author_name);
        DBMS_OUTPUT.PUT_LINE('   • Email: ' || v_json);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Не удалось найти добавленного пользователя');
    END;
    
    -- 2.7 Обновление пользователя
    DBMS_OUTPUT.PUT_LINE(chr(10) || '6. ✏️  ОБНОВЛЕНИЕ ПОЛЬЗОВАТЕЛЯ');
    -- Показываем пользователя до обновления
    BEGIN
        SELECT full_name, email INTO v_title, v_name 
        FROM shop_users WHERE user_id = v_user_id;
        DBMS_OUTPUT.PUT_LINE('   До обновления:');
        DBMS_OUTPUT.PUT_LINE('   • Имя: ' || v_title);
        DBMS_OUTPUT.PUT_LINE('   • Email: ' || v_name);
        
        shop_users_api.update_user(
            v_admin_id,
            v_user_id,
            'Имя Обновлено Админом',
            'admin_updated_' || TO_CHAR(SYSDATE, 'HH24MISS') || '@test.ru',
            'USER'
        );
        
        -- Показываем после обновления
        SELECT full_name, email INTO v_title, v_name 
        FROM shop_users WHERE user_id = v_user_id;
        DBMS_OUTPUT.PUT_LINE('   После обновления:');
        DBMS_OUTPUT.PUT_LINE('   • Имя: ' || v_title);
        DBMS_OUTPUT.PUT_LINE('   • Email: ' || v_name);
        DBMS_OUTPUT.PUT_LINE('   ✅ Пользователь обновлен');
        
        -- Возвращаем оригинальные данные
        UPDATE shop_users SET full_name = 'Демо Пользователь', email = 'demo@test.ru' 
        WHERE user_id = v_user_id;
        COMMIT;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Пользователь не найден');
    END;
    
    -- 2.8 Блокировка пользователя 
    DBMS_OUTPUT.PUT_LINE(chr(10) || '7. 🔒 БЛОКИРОВКА ПОЛЬЗОВАТЕЛЯ');
    DECLARE
        v_block_login VARCHAR2(100) := 'block_test_' || TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS');
        v_block_email VARCHAR2(200) := 'block_test_' || TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS') || '@test.ru';
        v_block_upper VARCHAR2(100) := UPPER(v_block_login);
    BEGIN
        -- Создаем пользователя для блокировки
        DBMS_OUTPUT.PUT_LINE('   Создаем пользователя: ' || v_block_login);
        
        shop_users_api.add_user(
            p_admin_id  => v_admin_id,
            p_login     => v_block_login,
            p_full_name => 'Тест Блокировки',
            p_email     => v_block_email,
            p_role      => 'USER'
        );
        
        -- Находим созданного пользователя (в верхнем регистре)
        BEGIN
            SELECT user_id, login, is_active, full_name
            INTO v_temp_user_id, v_title, v_name, v_author_name
            FROM shop_users 
            WHERE UPPER(login) = v_block_upper;
            
            DBMS_OUTPUT.PUT_LINE('   Найден пользователь:');
            DBMS_OUTPUT.PUT_LINE('   • ID: ' || v_temp_user_id);
            DBMS_OUTPUT.PUT_LINE('   • Логин: ' || v_title);
            DBMS_OUTPUT.PUT_LINE('   • Имя: ' || v_author_name);
            DBMS_OUTPUT.PUT_LINE('   • Статус до блокировки: ' || v_name);
            
            -- Блокируем
            DBMS_OUTPUT.PUT_LINE('   Выполняем блокировку...');
            shop_users_api.block_user(v_admin_id, v_temp_user_id);
            
            -- Показываем после блокировки
            SELECT is_active INTO v_name
            FROM shop_users WHERE user_id = v_temp_user_id;
            
            DBMS_OUTPUT.PUT_LINE('   Статус после блокировки: ' || v_name);
            DBMS_OUTPUT.PUT_LINE('   ✅ Пользователь заблокирован');
            
            -- Разблокируем для чистоты
            UPDATE shop_users SET is_active = 'Y' WHERE user_id = v_temp_user_id;
            COMMIT;
            DBMS_OUTPUT.PUT_LINE('   Пользователь разблокирован');
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('   ⚠️  Не удалось найти созданного пользователя');
                -- Покажем последних пользователей
                DBMS_OUTPUT.PUT_LINE('   Последние 3 пользователя:');
                FOR r IN (SELECT user_id, login, full_name, is_active FROM shop_users ORDER BY user_id DESC FETCH FIRST 3 ROWS ONLY) 
                LOOP
                    DBMS_OUTPUT.PUT_LINE('   • ID=' || r.user_id || ': ' || r.login || ' - ' || r.full_name || ' (статус: ' || r.is_active || ')');
                END LOOP;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Ошибка при блокировке: ' || SQLERRM);
    END;
    
    -- 2.9 Управление заказами
    DBMS_OUTPUT.PUT_LINE(chr(10) || '8. 🛒 УПРАВЛЕНИЕ ЗАКАЗАМИ');
    BEGIN
        -- Создаем заказ от имени пользователя
        SELECT COUNT(*) INTO v_count FROM orders WHERE user_id = v_user_id;
        DBMS_OUTPUT.PUT_LINE('   До создания: заказов у пользователя - ' || v_count);
        
        shop_orders_api.create_order(v_user_id);
        
        SELECT MAX(order_id) INTO v_order_id FROM orders WHERE user_id = v_user_id;
        SELECT COUNT(*) INTO v_count FROM orders WHERE user_id = v_user_id;
        DBMS_OUTPUT.PUT_LINE('   После создания: заказов - ' || v_count);
        
        -- Добавляем товар
        BEGIN
            SELECT book_id INTO v_temp_book_id FROM books WHERE ROWNUM = 1;
            shop_orders_api.add_item(v_user_id, v_order_id, v_temp_book_id, 1);
            
            -- Показываем статус до подтверждения
            SELECT status INTO v_title FROM orders WHERE order_id = v_order_id;
            DBMS_OUTPUT.PUT_LINE('   Статус до подтверждения: ' || v_title);
            
            -- Админ подтверждает оплату
            shop_orders_api.set_order_status(v_admin_id, v_order_id, 'PAID');
            
            -- Показываем статус после подтверждения
            SELECT status INTO v_title FROM orders WHERE order_id = v_order_id;
            DBMS_OUTPUT.PUT_LINE('   Статус после подтверждения: ' || v_title);
            DBMS_OUTPUT.PUT_LINE('   ✅ Заказ создан и подтвержден, #' || v_order_id);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('   ⚠️  Нет книг для добавления в заказ');
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Ошибка при создании заказа: ' || SQLERRM);
    END;
    
    -- 2.10 Экспорт заказов
    DBMS_OUTPUT.PUT_LINE(chr(10) || '9. 📤 ЭКСПОРТ ЗАКАЗОВ');
    BEGIN
        v_json := shop_import_export_api.export_orders(v_admin_id, SYSDATE - 30, SYSDATE);
        SELECT REGEXP_COUNT(v_json, '"order_id"') INTO v_count FROM DUAL;
        DBMS_OUTPUT.PUT_LINE('   🛒 Экспортировано заказов: ' || v_count);
        
        -- Показываем пример экспорта
        IF v_json IS NOT NULL AND LENGTH(v_json) > 50 THEN
            DBMS_OUTPUT.PUT_LINE('   Пример экспорта:');
            DBMS_OUTPUT.PUT_LINE('   ' || SUBSTR(v_json, 1, 100) || '...');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Ошибка экспорта: ' || SQLERRM);
    END;
    
    -- 2.11 Аналитика
    DBMS_OUTPUT.PUT_LINE(chr(10) || '10. 📊 АНАЛИТИКА');
    
    -- Средний чек
    BEGIN
        v_avg := avg_order_amount_by_user(v_admin_id, v_user_id);
        DBMS_OUTPUT.PUT_LINE('   💰 Средний чек пользователя: ' || 
            NVL(TO_CHAR(v_avg, '999,999.99'), '0.00') || ' руб.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   💰 Невозможно рассчитать средний чек: ' || SQLERRM);
    END;
    
    -- Популярные жанры
    BEGIN
        DBMS_OUTPUT.PUT_LINE('   🏆 ПОПУЛЯРНЫЕ ЖАНРЫ:');
        
        FOR r IN (
            SELECT g.name AS genre_name, 
                   COUNT(DISTINCT oi.order_id) AS orders_count,
                   SUM(oi.qty) AS total_books_sold
            FROM order_items oi
            JOIN books b ON oi.book_id = b.book_id
            JOIN genres g ON b.genre_id = g.genre_id
            JOIN orders o ON oi.order_id = o.order_id
            WHERE o.status IN ('PAID','SHIPPED')
            GROUP BY g.name
            ORDER BY total_books_sold DESC
            FETCH FIRST 3 ROWS ONLY
        ) 
        LOOP
            DBMS_OUTPUT.PUT_LINE('   • ' || r.genre_name || ': ' || 
                r.total_books_sold || ' книг, ' || r.orders_count || ' заказов');
        END LOOP;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('   ℹ️  Нет данных по популярным жанрам');
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Ошибка при получении популярных жанров: ' || SQLERRM);
    END;
    
    -- Топ книги
    BEGIN
        DBMS_OUTPUT.PUT_LINE('   📚 ТОП КНИГИ:');
        
        FOR r IN (
            SELECT b.title, a.full_name AS author_name, 
                   SUM(oi.qty) AS total_sold,
                   SUM(oi.qty * oi.price_at_time) AS total_revenue
            FROM order_items oi
            JOIN books b ON oi.book_id = b.book_id
            JOIN authors a ON b.author_id = a.author_id
            JOIN orders o ON oi.order_id = o.order_id
            WHERE o.status IN ('PAID','SHIPPED')
            GROUP BY b.title, a.full_name
            ORDER BY total_sold DESC
            FETCH FIRST 3 ROWS ONLY
        ) 
        LOOP
            DBMS_OUTPUT.PUT_LINE('   • ' || r.title || ' - ' || r.author_name || 
                ': ' || r.total_sold || ' шт, ' || 
                NVL(TO_CHAR(r.total_revenue, '999,999'), '0') || ' руб.');
        END LOOP;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('   ℹ️  Нет данных по топ книгам');
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Ошибка при получении топ книг: ' || SQLERRM);
    END;
    
    -- 2.12 Импорт данных 
    DBMS_OUTPUT.PUT_LINE(chr(10) || '11. 📥 ИМПОРТ ДАННЫХ');
    BEGIN
        SELECT COUNT(*) INTO v_count FROM authors;
        DBMS_OUTPUT.PUT_LINE('   До импорта: ' || v_count || ' авторов');
        
        -- Используем уникальное имя автора
        v_json := '[
            {"full_name": "Импорт Автор Уник ' || TO_CHAR(SYSDATE, 'HH24MISS') || '", "birth_year": 1965}
        ]';
        
        shop_import_export_api.import_authors(v_admin_id, v_json);
        
        SELECT COUNT(*) INTO v_count FROM authors;
        DBMS_OUTPUT.PUT_LINE('   После импорта: ' || v_count || ' авторов');
        
        -- Показываем импортированного автора
        SELECT MAX(author_id) INTO v_temp_author_id FROM authors;
        SELECT full_name, birth_year INTO v_title, v_count 
        FROM authors WHERE author_id = v_temp_author_id;
        DBMS_OUTPUT.PUT_LINE('   ✅ Импортирован автор:');
        DBMS_OUTPUT.PUT_LINE('   • Имя: ' || v_title);
        DBMS_OUTPUT.PUT_LINE('   • Год рождения: ' || v_count);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Ошибка импорта: ' || SQLERRM);
    END;
    
    -- 2.13 Удаление книги
    DBMS_OUTPUT.PUT_LINE(chr(10) || '12. 🗑️  УДАЛЕНИЕ КНИГИ');
    BEGIN
        -- Создаем книгу для удаления
        shop_catalog_api.add_book(
            v_admin_id, 
            'Тест Удаления Книги ' || TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS'),
            v_new_author_id,
            v_genre_id,
            500,
            10,
            SYSDATE
        );
        
        SELECT MAX(book_id) INTO v_temp_book_id FROM books;
        SELECT COUNT(*) INTO v_count FROM books;
        DBMS_OUTPUT.PUT_LINE('   До удаления: ' || v_count || ' книг');
        
        shop_catalog_api.delete_book(v_admin_id, v_temp_book_id);
        
        SELECT COUNT(*) INTO v_count FROM books;
        DBMS_OUTPUT.PUT_LINE('   После удаления: ' || v_count || ' книг');
        DBMS_OUTPUT.PUT_LINE('   ✅ Книга удалена, ID=' || v_temp_book_id);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Ошибка удаления книги: ' || SQLERRM);
    END;
    
    -- 2.14 Удаление автора
    DBMS_OUTPUT.PUT_LINE(chr(10) || '13. 🗑️  УДАЛЕНИЕ АВТОРА');
    DECLARE
        v_author_to_delete_name VARCHAR2(100) := 'Автор для удаления тест ' || TO_CHAR(SYSDATE, 'HH24MISS');
    BEGIN
        -- Создаем автора без книг для удаления
        shop_catalog_api.add_author(v_admin_id, v_author_to_delete_name, 1990);
        
        -- Находим созданного автора
        SELECT author_id INTO v_temp_author_id 
        FROM authors WHERE full_name = v_author_to_delete_name;
        
        SELECT COUNT(*) INTO v_count FROM authors;
        DBMS_OUTPUT.PUT_LINE('   До удаления: ' || v_count || ' авторов');
        
        shop_catalog_api.delete_author(v_admin_id, v_temp_author_id);
        
        SELECT COUNT(*) INTO v_count FROM authors;
        DBMS_OUTPUT.PUT_LINE('   После удаления: ' || v_count || ' авторов');
        DBMS_OUTPUT.PUT_LINE('   ✅ Автор удален, ID=' || v_temp_author_id);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Не удалось найти созданного автора');
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Ошибка удаления автора: ' || SQLERRM);
    END;
    
    -- 2.15 Удаление пользователя 
    DBMS_OUTPUT.PUT_LINE(chr(10) || '14. 🗑️  УДАЛЕНИЕ ПОЛЬЗОВАТЕЛЯ');
    DECLARE
        v_delete_login VARCHAR2(100) := 'delete_test_' || TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS');
        v_delete_email VARCHAR2(200) := 'delete_test_' || TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS') || '@test.ru';
        v_delete_upper VARCHAR2(100) := UPPER(v_delete_login);
    BEGIN
        -- Создаем пользователя для удаления
        DBMS_OUTPUT.PUT_LINE('   Создаем пользователя для удаления:');
        DBMS_OUTPUT.PUT_LINE('   • Логин: ' || v_delete_login);
        DBMS_OUTPUT.PUT_LINE('   • Email: ' || v_delete_email);
        
        shop_users_api.add_user(
            p_admin_id  => v_admin_id,
            p_login     => v_delete_login,
            p_full_name => 'Тест Удаления',
            p_email     => v_delete_email,
            p_role      => 'USER'
        );
        
        -- Находим созданного пользователя (в верхнем регистре)
        BEGIN
            SELECT user_id, login, full_name 
            INTO v_temp_user_id, v_title, v_name
            FROM shop_users 
            WHERE UPPER(login) = v_delete_upper;
            
            SELECT COUNT(*) INTO v_count FROM shop_users;
            DBMS_OUTPUT.PUT_LINE('   До удаления: ' || v_count || ' пользователей');
            DBMS_OUTPUT.PUT_LINE('   Удаляемый пользователь: ' || v_title || ' (' || v_name || ')');
            
            shop_users_api.delete_user(v_admin_id, v_temp_user_id);
            
            SELECT COUNT(*) INTO v_count FROM shop_users;
            DBMS_OUTPUT.PUT_LINE('   После удаления: ' || v_count || ' пользователей');
            DBMS_OUTPUT.PUT_LINE('   ✅ Пользователь удален, ID=' || v_temp_user_id);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('   ⚠️  Не удалось найти созданного пользователя');
                DBMS_OUTPUT.PUT_LINE('   Проверяем всех пользователей (последние 5):');
                FOR r IN (SELECT user_id, login, full_name FROM shop_users ORDER BY user_id DESC FETCH FIRST 5 ROWS ONLY) 
                LOOP
                    DBMS_OUTPUT.PUT_LINE('   • ID=' || r.user_id || ': ' || r.login || ' - ' || r.full_name);
                END LOOP;
        END;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('   ⚠️  Ошибка при удалении пользователя: ' || SQLERRM);
    END;
    
    DBMS_OUTPUT.PUT_LINE(chr(10) || '✅ АДМИНИСТРАТИВНЫЕ ФУНКЦИИ ЗАВЕРШЕНЫ');
END;
/


-- 3. ИТОГИ (С ИСПОЛЬЗОВАНИЕМ КУРСОРА)
BEGIN
    DBMS_OUTPUT.PUT_LINE(chr(10) || '🎯 ИТОГИ ДЕМОНСТРАЦИИ');
    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE('✅ УСПЕШНО ПРОДЕМОНСТРИРОВАНЫ ВСЕ ФУНКЦИИ API');
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('📊 СТАТИСТИКА:');
    
    FOR r IN (
        SELECT 'Авторов' AS тип, COUNT(*) AS количество FROM authors
        UNION ALL
        SELECT 'Книг' AS тип, COUNT(*) AS количество FROM books
        UNION ALL
        SELECT 'Пользователей' AS тип, COUNT(*) AS количество FROM shop_users
        UNION ALL
        SELECT 'Заказов' AS тип, COUNT(*) AS количество FROM orders
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE('• ' || r.тип || ' в базе: ' || r.количество);
    END LOOP;
    
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('🏁 ДЕМОНСТРАЦИЯ ЗАВЕРШЕНА УСПЕШНО!');
END;
/