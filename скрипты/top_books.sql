create or replace FUNCTION top_books(
  p_admin_id IN NUMBER,      -- Только админ может вызывать
  p_limit IN NUMBER DEFAULT 10
) RETURN SYS_REFCURSOR IS
  v_cur SYS_REFCURSOR;
  v_role shop_users.role_name%TYPE;
BEGIN
  -- 1. ПРОВЕРКА ПРАВ АДМИНИСТРАТОРА
  IF p_admin_id IS NULL OR p_admin_id <= 0 THEN
    RAISE_APPLICATION_ERROR(-20701, 
      'ID администратора должен быть положительным числом');
  END IF;
  
  BEGIN
    SELECT role_name INTO v_role
    FROM shop_users
    WHERE user_id = p_admin_id 
      AND is_active = 'Y';
    
    IF v_role != 'ADMIN' THEN
      RAISE_APPLICATION_ERROR(-20702, 
        'Доступ запрещен. Функция доступна только администраторам');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20703, 
        'Администратор не найден или заблокирован');
  END;
  
  -- 2. ВАЛИДАЦИЯ ПАРАМЕТРА LIMIT
  IF p_limit IS NULL OR p_limit <= 0 THEN
    RAISE_APPLICATION_ERROR(-20704, 
      'Лимит должен быть положительным числом. Получено: ' || p_limit);
  END IF;
  
  IF p_limit > 100 THEN
    RAISE_APPLICATION_ERROR(-20705, 
      'Лимит не может превышать 100. Получено: ' || p_limit);
  END IF;
  
  -- 3. ОТКРЫТИЕ КУРСОРА
  OPEN v_cur FOR
    SELECT b.book_id,
           b.title,
           a.full_name AS author_name,
           g.name AS genre_name,
           SUM(oi.qty) AS total_sold,
           SUM(oi.qty * oi.price_at_time) AS total_revenue,
           ROUND(AVG(oi.price_at_time), 2) AS avg_price
      FROM orders o
      JOIN order_items oi ON o.order_id = oi.order_id
      JOIN books b ON oi.book_id = b.book_id
      JOIN authors a ON b.author_id = a.author_id
      LEFT JOIN genres g ON b.genre_id = g.genre_id
     WHERE o.status IN ('PAID','SHIPPED')
     GROUP BY b.book_id, b.title, a.full_name, g.name
     HAVING SUM(oi.qty) > 0  -- Только книги с продажами
     ORDER BY total_sold DESC, total_revenue DESC
     FETCH FIRST p_limit ROWS ONLY;
  
  RETURN v_cur;
  
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    -- Нет данных - возвращаем пустой курсор
    OPEN v_cur FOR
      SELECT CAST(NULL AS NUMBER) AS book_id,
             CAST(NULL AS VARCHAR2(500)) AS title,
             CAST(NULL AS VARCHAR2(200)) AS author_name,
             CAST(NULL AS VARCHAR2(100)) AS genre_name,
             CAST(NULL AS NUMBER) AS total_sold,
             CAST(NULL AS NUMBER) AS total_revenue,
             CAST(NULL AS NUMBER) AS avg_price
      FROM DUAL
      WHERE 1 = 0;
    RETURN v_cur;
    
  WHEN INVALID_CURSOR THEN
    RAISE_APPLICATION_ERROR(-20706, 'Ошибка создания курсора для топ-книг');
    
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(-20707, 
      'Ошибка получения топ-книг: ' || SQLERRM);
END top_books;
/