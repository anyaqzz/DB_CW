create or replace FUNCTION popular_genres(
  p_admin_id IN NUMBER,      -- Только админ может вызывать
  p_limit IN NUMBER DEFAULT 10
) RETURN SYS_REFCURSOR IS
  v_cur SYS_REFCURSOR;
  v_role shop_users.role_name%TYPE;
BEGIN
  -- 1. ПРОВЕРКА ПРАВ АДМИНИСТРАТОРА
  IF p_admin_id IS NULL OR p_admin_id <= 0 THEN
    RAISE_APPLICATION_ERROR(-20501, 
      'ID администратора должен быть положительным числом');
  END IF;
  
  BEGIN
    SELECT role_name INTO v_role
    FROM shop_users
    WHERE user_id = p_admin_id 
      AND is_active = 'Y';
    
    IF v_role != 'ADMIN' THEN
      RAISE_APPLICATION_ERROR(-20502, 
        'Доступ запрещен. Функция доступна только администраторам');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20503, 
        'Администратор не найден или заблокирован');
  END;
  
  -- 2. ВАЛИДАЦИЯ ВХОДНОГО ПАРАМЕТРА
  IF p_limit IS NULL OR p_limit <= 0 THEN
    RAISE_APPLICATION_ERROR(-20504, 
      'Лимит должен быть положительным числом. Получено: ' || p_limit);
  END IF;
  
  IF p_limit > 100 THEN
    RAISE_APPLICATION_ERROR(-20505, 
      'Лимит не может превышать 100. Получено: ' || p_limit);
  END IF;
  
  -- 3. ОТКРЫТИЕ КУРСОРА С ДАННЫМИ
  OPEN v_cur FOR
    SELECT g.genre_id,
           g.name AS genre_name,
           COUNT(DISTINCT o.order_id) AS orders_count,
           SUM(oi.qty) AS total_books_sold,
           SUM(oi.qty * oi.price_at_time) AS total_revenue,
           COUNT(DISTINCT b.book_id) AS unique_books_count,
           ROUND(AVG(oi.price_at_time), 2) AS avg_book_price
      FROM orders o
      JOIN order_items oi ON o.order_id = oi.order_id
      JOIN books b ON oi.book_id = b.book_id
      JOIN genres g ON b.genre_id = g.genre_id
     WHERE o.status IN ('PAID','SHIPPED')
       AND oi.qty > 0  -- Только реальные продажи
     GROUP BY g.genre_id, g.name
     HAVING SUM(oi.qty) > 0  -- Только жанры с продажами
     ORDER BY total_books_sold DESC, total_revenue DESC
     FETCH FIRST p_limit ROWS ONLY;
  
  -- 4. ВОЗВРАТ КУРСОРА
  RETURN v_cur;
  
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    -- Открываем пустой курсор, если нет данных
    OPEN v_cur FOR
      SELECT NULL AS genre_id,
             NULL AS genre_name,
             NULL AS orders_count,
             NULL AS total_books_sold,
             NULL AS total_revenue,
             NULL AS unique_books_count,
             NULL AS avg_book_price
      FROM DUAL
      WHERE 1 = 0;
    RETURN v_cur;
    
  WHEN INVALID_CURSOR THEN
    RAISE_APPLICATION_ERROR(-20506, 
      'Ошибка создания курсора для популярных жанров');
      
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(-20507, 
      'Ошибка получения популярных жанров: ' || SQLERRM);
END popular_genres;
/