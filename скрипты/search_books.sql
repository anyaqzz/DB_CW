create or replace FUNCTION search_books(
  p_title     IN VARCHAR2 DEFAULT NULL,
  p_author    IN VARCHAR2 DEFAULT NULL,
  p_genre     IN VARCHAR2 DEFAULT NULL,
  p_price_min IN NUMBER   DEFAULT NULL,
  p_price_max IN NUMBER   DEFAULT NULL,
  p_sort_key  IN VARCHAR2 DEFAULT 'title',
  p_sort_dir  IN VARCHAR2 DEFAULT 'ASC'
) RETURN SYS_REFCURSOR IS
  v_cur SYS_REFCURSOR;
BEGIN
  -- 1. ВАЛИДАЦИЯ ПАРАМЕТРОВ
  IF p_price_min IS NOT NULL AND p_price_min < 0 THEN
    RAISE_APPLICATION_ERROR(-20604, 'Минимальная цена не может быть отрицательной');
  END IF;
  
  IF p_price_max IS NOT NULL AND p_price_max < 0 THEN
    RAISE_APPLICATION_ERROR(-20605, 'Максимальная цена не может быть отрицательной');
  END IF;
  
  IF p_price_min IS NOT NULL AND p_price_max IS NOT NULL AND p_price_min > p_price_max THEN
    RAISE_APPLICATION_ERROR(-20606, 'Минимальная цена не может быть больше максимальной');
  END IF;
  
  IF p_sort_key NOT IN ('title', 'price', 'author', 'published_at') THEN
    RAISE_APPLICATION_ERROR(-20609, 'Некорректный ключ сортировки');
  END IF;
  
  IF p_sort_dir NOT IN ('ASC', 'DESC') THEN
    RAISE_APPLICATION_ERROR(-20610, 'Некорректное направление сортировки');
  END IF;
  
  -- 2. ОТКРЫТИЕ КУРСОРА С ПРАВИЛЬНОЙ СОРТИРОВКОЙ
  IF p_sort_dir = 'ASC' THEN
    OPEN v_cur FOR
      SELECT b.book_id,
             b.title,
             a.full_name AS author_name,
             g.name      AS genre_name,
             b.price,
             b.stock_qty,
             b.published_at
        FROM books b
        JOIN authors a ON b.author_id = a.author_id
        LEFT JOIN genres g ON b.genre_id = g.genre_id
       WHERE (p_title IS NULL OR LOWER(b.title) LIKE '%' || LOWER(p_title) || '%')
         AND (p_author IS NULL OR LOWER(a.full_name) LIKE '%' || LOWER(p_author) || '%')
         AND (p_genre IS NULL OR LOWER(g.name) LIKE '%' || LOWER(p_genre) || '%')
         AND (p_price_min IS NULL OR b.price >= p_price_min)
         AND (p_price_max IS NULL OR b.price <= p_price_max)
         AND b.stock_qty > 0
       ORDER BY
         CASE p_sort_key
           WHEN 'title'  THEN b.title
           WHEN 'author' THEN a.full_name
           ELSE NULL
         END
         ASC,
         CASE p_sort_key
           WHEN 'price'  THEN b.price
           ELSE 0
         END
         ASC,
         CASE p_sort_key
           WHEN 'published_at' THEN b.published_at
           ELSE DATE '1900-01-01'
         END
         ASC
       FETCH FIRST 1000 ROWS ONLY;
  ELSE -- p_sort_dir = 'DESC'
    OPEN v_cur FOR
      SELECT b.book_id,
             b.title,
             a.full_name AS author_name,
             g.name      AS genre_name,
             b.price,
             b.stock_qty,
             b.published_at
        FROM books b
        JOIN authors a ON b.author_id = a.author_id
        LEFT JOIN genres g ON b.genre_id = g.genre_id
       WHERE (p_title IS NULL OR LOWER(b.title) LIKE '%' || LOWER(p_title) || '%')
         AND (p_author IS NULL OR LOWER(a.full_name) LIKE '%' || LOWER(p_author) || '%')
         AND (p_genre IS NULL OR LOWER(g.name) LIKE '%' || LOWER(p_genre) || '%')
         AND (p_price_min IS NULL OR b.price >= p_price_min)
         AND (p_price_max IS NULL OR b.price <= p_price_max)
         AND b.stock_qty > 0
       ORDER BY
         CASE p_sort_key
           WHEN 'title'  THEN b.title
           WHEN 'author' THEN a.full_name
           ELSE NULL
         END
         DESC,
         CASE p_sort_key
           WHEN 'price'  THEN b.price
           ELSE 0
         END
         DESC,
         CASE p_sort_key
           WHEN 'published_at' THEN b.published_at
           ELSE DATE '9999-12-31'
         END
         DESC
       FETCH FIRST 1000 ROWS ONLY;
  END IF;
  
  RETURN v_cur;
  
EXCEPTION
  WHEN OTHERS THEN
    -- При любой ошибке возвращаем пустой курсор
    BEGIN
      OPEN v_cur FOR
        SELECT CAST(NULL AS NUMBER) AS book_id,
               CAST(NULL AS VARCHAR2(500)) AS title,
               CAST(NULL AS VARCHAR2(200)) AS author_name,
               CAST(NULL AS VARCHAR2(100)) AS genre_name,
               CAST(NULL AS NUMBER(10,2)) AS price,
               CAST(NULL AS NUMBER) AS stock_qty,
               CAST(NULL AS DATE) AS published_at
        FROM DUAL
        WHERE 1 = 0;
      RETURN v_cur;
    EXCEPTION
      WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20699, 
          'Критическая ошибка в функции поиска книг: ' || SQLERRM);
    END;
END search_books;
/