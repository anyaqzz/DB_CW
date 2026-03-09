create or replace FUNCTION avg_order_amount_by_user(
  p_admin_id IN NUMBER,          -- Только админ может вызывать
  p_target_user_id  IN NUMBER    -- Чью статистику запрашивает админ
) RETURN NUMBER IS
  v_avg NUMBER(12,2);
  v_role shop_users.role_name%TYPE;
BEGIN
  -- 1. БАЗОВАЯ ВАЛИДАЦИЯ
  IF p_admin_id IS NULL OR p_admin_id <= 0 THEN
    RAISE_APPLICATION_ERROR(-20401, 
      'ID администратора должен быть положительным числом');
  END IF;
  
  IF p_target_user_id IS NULL OR p_target_user_id <= 0 THEN
    RAISE_APPLICATION_ERROR(-20402, 
      'ID целевого пользователя должен быть положительным числом');
  END IF;
  
  -- 2. ПРОВЕРКА ЧТО ВЫЗЫВАЮЩИЙ - АДМИНИСТРАТОР
  BEGIN
    SELECT role_name INTO v_role
    FROM shop_users
    WHERE user_id = p_admin_id 
      AND is_active = 'Y';
    
    IF v_role != 'ADMIN' THEN
      RAISE_APPLICATION_ERROR(-20403, 
        'Доступ запрещен. Функция доступна только администраторам');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20404, 
        'Администратор не найден или заблокирован');
  END;
  
  -- 3. ПРОВЕРКА СУЩЕСТВОВАНИЯ ЦЕЛЕВОГО ПОЛЬЗОВАТЕЛЯ
  DECLARE
    v_user_exists NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_user_exists
    FROM shop_users
    WHERE user_id = p_target_user_id;
    
    IF v_user_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20405, 
        'Целевой пользователь не найден');
    END IF;
  END;
  
  -- 4. ОСНОВНОЙ РАСЧЕТ
  SELECT ROUND(AVG(order_sum), 2)
    INTO v_avg
    FROM (
      SELECT SUM(oi.qty * oi.price_at_time) AS order_sum
        FROM orders o
        JOIN order_items oi ON o.order_id = oi.order_id
       WHERE o.user_id = p_target_user_id
         AND o.status IN ('PAID','SHIPPED')
       GROUP BY o.order_id
    );
  
  -- 5. ОБРАБОТКА РЕЗУЛЬТАТА
  RETURN NVL(v_avg, 0);
  
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    -- Нет завершенных заказов
    RETURN 0;
    
  WHEN TOO_MANY_ROWS THEN
    RAISE_APPLICATION_ERROR(-20406, 
      'Внутренняя ошибка расчета');
      
  WHEN VALUE_ERROR THEN
    RAISE_APPLICATION_ERROR(-20407, 
      'Ошибка преобразования данных');
      
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(-20408, 
      'Ошибка расчета средней суммы заказа: ' || SQLERRM);
END avg_order_amount_by_user;
/