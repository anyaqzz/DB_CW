create or replace PACKAGE shop_orders_api AUTHID DEFINER AS
  PROCEDURE create_order(p_user_id IN NUMBER);
  PROCEDURE add_item(p_user_id IN NUMBER, p_order_id IN NUMBER, p_book_id IN NUMBER, p_qty IN NUMBER);
  PROCEDURE remove_item(p_user_id IN NUMBER, p_order_id IN NUMBER, p_book_id IN NUMBER);
  PROCEDURE update_item_qty(p_user_id IN NUMBER, p_order_id IN NUMBER, p_book_id IN NUMBER, p_qty IN NUMBER);
  PROCEDURE set_order_status(p_user_id IN NUMBER, p_order_id IN NUMBER, p_status IN VARCHAR2);
END shop_orders_api;
/

create or replace PACKAGE BODY shop_orders_api AS

  -- Вспомогательная функция проверки прав на заказ
  FUNCTION check_order_access(
    p_user_id  IN NUMBER,
    p_order_id IN NUMBER
  ) RETURN BOOLEAN IS
    v_order_user_id orders.user_id%TYPE;
    v_role shop_users.role_name%TYPE;
  BEGIN
    -- Проверяем, администратор ли
    BEGIN
      SELECT role_name INTO v_role
      FROM shop_users 
      WHERE user_id = p_user_id AND is_active = 'Y';
      
      IF v_role = 'ADMIN' THEN
        RETURN TRUE; -- Администратор видит все
      END IF;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN FALSE;
    END;
    
    -- Проверяем, принадлежит ли заказ пользователю
    BEGIN
      SELECT user_id INTO v_order_user_id
      FROM orders
      WHERE order_id = p_order_id;
      
      RETURN v_order_user_id = p_user_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN FALSE;
    END;
  END check_order_access;

  -------------------------------------------------------------------
  -- Создание заказа (пользователь для себя)
  -------------------------------------------------------------------
  PROCEDURE create_order(p_user_id IN NUMBER) IS
    v_role shop_users.role_name%TYPE;
  BEGIN
    -- Валидация
    IF p_user_id IS NULL OR p_user_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20201, 'ID пользователя должен быть положительным числом');
    END IF;
    
    -- Проверка пользователя и роли
    BEGIN
      SELECT role_name INTO v_role
      FROM shop_users
      WHERE user_id = p_user_id AND is_active = 'Y';
      
      IF v_role = 'ADMIN' THEN
        RAISE_APPLICATION_ERROR(-20204, 'Администратор не может создавать заказы');
      END IF;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20202, 'Пользователь не найден или заблокирован');
    END;
    
    -- Создание заказа
    INSERT INTO orders(user_id, status, created_at)
    VALUES (p_user_id, 'NEW', SYSDATE);
    
    COMMIT;
    
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20203, 'Ошибка создания заказа: ' || SQLERRM);
  END create_order;

  -------------------------------------------------------------------
  -- Добавление товара в заказ (доступ к заказу)
  -------------------------------------------------------------------
  PROCEDURE add_item(
    p_user_id  IN NUMBER,   -- Кто добавляет
    p_order_id IN NUMBER, 
    p_book_id  IN NUMBER, 
    p_qty      IN NUMBER
  ) IS
    v_price NUMBER(10,2);
    v_stock NUMBER;
  BEGIN
    -- Проверка доступа к заказу
    IF NOT check_order_access(p_user_id, p_order_id) THEN
      RAISE_APPLICATION_ERROR(-20220, 'Доступ к заказу запрещен');
    END IF;
    
    -- Остальной код без изменений...
    IF p_order_id IS NULL OR p_order_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20211, 'ID заказа должен быть положительным числом');
    END IF;
    
    IF p_book_id IS NULL OR p_book_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20212, 'ID книги должен быть положительным числом');
    END IF;
    
    IF p_qty IS NULL OR p_qty <= 0 OR p_qty > 999 THEN
      RAISE_APPLICATION_ERROR(-20213, 'Количество должно быть от 1 до 999');
    END IF;
    
    DECLARE
      v_exists NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_exists
      FROM orders
      WHERE order_id = p_order_id AND status = 'NEW';
      
      IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(-20214, 'Заказ не найден или уже обработан');
      END IF;
    END;
    
    BEGIN
      SELECT price, stock_qty INTO v_price, v_stock
      FROM books 
      WHERE book_id = p_book_id;
      
      IF v_stock < p_qty THEN
        RAISE_APPLICATION_ERROR(-20215, 'Недостаточно книг на складе');
      END IF;
      
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20216, 'Книга не найдена');
    END;
    
    DECLARE
      v_duplicate NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_duplicate
      FROM order_items
      WHERE order_id = p_order_id AND book_id = p_book_id;
        
      IF v_duplicate > 0 THEN
        RAISE_APPLICATION_ERROR(-20217, 'Книга уже есть в заказе. Используйте update_item_qty');
      END IF;
    END;
    
    BEGIN
      UPDATE books 
      SET stock_qty = stock_qty - p_qty
      WHERE book_id = p_book_id 
        AND stock_qty >= p_qty;
      
      IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20218, 'Недостаточно книг на складе (параллельное изменение)');
      END IF;
      
      INSERT INTO order_items(order_id, book_id, qty, price_at_time)
      VALUES (p_order_id, p_book_id, p_qty, v_price);
      
      COMMIT;
      
    EXCEPTION
      WHEN OTHERS THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20219, 'Ошибка добавления позиции: ' || SQLERRM);
    END;
    
  END add_item;

  -------------------------------------------------------------------
  -- Удаление товара из заказа (доступ к заказу)
  -------------------------------------------------------------------
  PROCEDURE remove_item(
    p_user_id  IN NUMBER,   -- Кто удаляет
    p_order_id IN NUMBER, 
    p_book_id  IN NUMBER
  ) IS
    v_qty NUMBER;
  BEGIN
    -- Проверка доступа к заказу
    IF NOT check_order_access(p_user_id, p_order_id) THEN
      RAISE_APPLICATION_ERROR(-20237, 'Доступ к заказу запрещен');
    END IF;
    
    -- Остальной код без изменений...
    IF p_order_id IS NULL OR p_order_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20231, 'ID заказа должен быть положительным числом');
    END IF;
    
    IF p_book_id IS NULL OR p_book_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20232, 'ID книги должен быть положительным числом');
    END IF;
    
    DECLARE
      v_exists NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_exists
      FROM orders
      WHERE order_id = p_order_id AND status = 'NEW';
      
      IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(-20233, 'Заказ не найден или уже обработан');
      END IF;
    END;
    
    BEGIN
      SELECT qty INTO v_qty
      FROM order_items
      WHERE order_id = p_order_id AND book_id = p_book_id;
      
      DELETE FROM order_items 
      WHERE order_id = p_order_id AND book_id = p_book_id;
      
      IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20234, 'Позиция не найдена в заказе');
      END IF;
      
      UPDATE books 
      SET stock_qty = stock_qty + v_qty 
      WHERE book_id = p_book_id;
      
      COMMIT;
      
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20235, 'Позиция не найдена в заказе');
      WHEN OTHERS THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20236, 'Ошибка удаления позиции: ' || SQLERRM);
    END;
    
  END remove_item;

  -------------------------------------------------------------------
  -- Изменение количества товара в заказе (доступ к заказу)
  -------------------------------------------------------------------
  PROCEDURE update_item_qty(
    p_user_id  IN NUMBER,   -- Кто изменяет
    p_order_id IN NUMBER, 
    p_book_id  IN NUMBER, 
    p_qty      IN NUMBER
  ) IS
    v_old_qty NUMBER;
    v_delta   NUMBER;
  BEGIN
    -- Проверка доступа к заказу
    IF NOT check_order_access(p_user_id, p_order_id) THEN
      RAISE_APPLICATION_ERROR(-20249, 'Доступ к заказу запрещен');
    END IF;
    
    -- Остальной код без изменений...
    IF p_order_id IS NULL OR p_order_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20241, 'ID заказа должен быть положительным числом');
    END IF;
    
    IF p_book_id IS NULL OR p_book_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20242, 'ID книги должен быть положительным числом');
    END IF;
    
    IF p_qty IS NULL OR p_qty <= 0 OR p_qty > 999 THEN
      RAISE_APPLICATION_ERROR(-20243, 'Количество должно быть от 1 до 999');
    END IF;
    
    DECLARE
      v_exists NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_exists
      FROM orders
      WHERE order_id = p_order_id AND status = 'NEW';
      
      IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(-20244, 'Заказ не найден или уже обработан');
      END IF;
    END;
    
    BEGIN
      SELECT qty INTO v_old_qty
      FROM order_items
      WHERE order_id = p_order_id AND book_id = p_book_id;
      
      IF v_old_qty = p_qty THEN
        RAISE_APPLICATION_ERROR(-20245, 'Новое количество совпадает с текущим');
      END IF;
      
      v_delta := p_qty - v_old_qty;
      
      IF v_delta > 0 THEN
        UPDATE books 
        SET stock_qty = stock_qty - v_delta
        WHERE book_id = p_book_id 
          AND stock_qty >= v_delta;
        
        IF SQL%ROWCOUNT = 0 THEN
          RAISE_APPLICATION_ERROR(-20246, 'Недостаточно книг на складе');
        END IF;
      ELSE
        UPDATE books 
        SET stock_qty = stock_qty + ABS(v_delta)
        WHERE book_id = p_book_id;
      END IF;
      
      UPDATE order_items 
      SET qty = p_qty 
      WHERE order_id = p_order_id AND book_id = p_book_id;
      
      COMMIT;
      
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20247, 'Позиция не найдена в заказе');
      WHEN OTHERS THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20248, 'Ошибка изменения количества: ' || SQLERRM);
    END;
    
  END update_item_qty;

  -------------------------------------------------------------------
  -- Изменение статуса заказа (только администратор или владелец)
  -------------------------------------------------------------------
  PROCEDURE set_order_status(
    p_user_id  IN NUMBER,   -- Кто меняет статус
    p_order_id IN NUMBER, 
    p_status   IN VARCHAR2
  ) IS
    v_current_status orders.status%TYPE;
    v_order_user_id  orders.user_id%TYPE;
    v_role shop_users.role_name%TYPE;
  BEGIN
    -- Проверка доступа к заказу
    IF NOT check_order_access(p_user_id, p_order_id) THEN
      RAISE_APPLICATION_ERROR(-20267, 'Доступ к заказу запрещен');
    END IF;
    
    -- Остальной код с небольшими изменениями...
    IF p_order_id IS NULL OR p_order_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20261, 'ID заказа должен быть положительным числом');
    END IF;
    
    IF p_status IS NULL OR p_status NOT IN ('NEW', 'PAID', 'CANCELLED') THEN
      RAISE_APPLICATION_ERROR(-20262, 'Некорректный статус заказа');
    END IF;
    
    BEGIN
      SELECT status, user_id INTO v_current_status, v_order_user_id
      FROM orders
      WHERE order_id = p_order_id;
      
      -- Проверяем, администратор ли
      BEGIN
        SELECT role_name INTO v_role
        FROM shop_users 
        WHERE user_id = p_user_id AND is_active = 'Y';
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          v_role := 'USER';
      END;
      
      -- Только администратор может переводить в PAID
      IF p_status = 'PAID' AND v_role != 'ADMIN' THEN
        RAISE_APPLICATION_ERROR(-20268, 'Только администратор может подтверждать оплату');
      END IF;
      
      -- Остальные проверки
      IF v_current_status = 'CANCELLED' AND p_status != 'CANCELLED' THEN
        RAISE_APPLICATION_ERROR(-20263, 'Нельзя изменить статус отмененного заказа');
      END IF;
      
      IF v_current_status = p_status THEN
        RAISE_APPLICATION_ERROR(-20264, 'Заказ уже имеет этот статус');
      END IF;
      
      UPDATE orders 
      SET status = p_status, updated_at = SYSDATE 
      WHERE order_id = p_order_id;
      
      IF p_status = 'CANCELLED' AND v_current_status != 'CANCELLED' THEN
        UPDATE books b
        SET stock_qty = stock_qty + (
          SELECT oi.qty
          FROM order_items oi
          WHERE oi.order_id = p_order_id 
            AND oi.book_id = b.book_id
        )
        WHERE EXISTS (
          SELECT 1
          FROM order_items oi
          WHERE oi.order_id = p_order_id 
            AND oi.book_id = b.book_id
        );
      END IF;
      
      COMMIT;
      
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20265, 'Заказ не найден');
      WHEN OTHERS THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20266, 'Ошибка смены статуса заказа: ' || SQLERRM);
    END;
    
  END set_order_status;

END shop_orders_api;
/