create or replace PACKAGE shop_catalog_api AUTHID DEFINER AS
  -- Авторы (только для администраторов)
  PROCEDURE add_author(p_admin_id IN NUMBER, p_full_name IN VARCHAR2, p_birth_year IN NUMBER);
  PROCEDURE delete_author(p_admin_id IN NUMBER, p_author_id IN NUMBER);

  -- Книги (только для администраторов)
  PROCEDURE add_book(p_admin_id IN NUMBER, p_title IN VARCHAR2, p_author_id IN NUMBER, 
                     p_genre_id IN NUMBER, p_price IN NUMBER, p_stock_qty IN NUMBER, 
                     p_published_at IN DATE);
  PROCEDURE update_book(p_admin_id IN NUMBER, p_book_id IN NUMBER, p_title IN VARCHAR2, 
                        p_author_id IN NUMBER, p_genre_id IN NUMBER, p_price IN NUMBER, 
                        p_stock_qty IN NUMBER, p_published_at IN DATE);
  PROCEDURE delete_book(p_admin_id IN NUMBER, p_book_id IN NUMBER);
END shop_catalog_api;
/

create or replace PACKAGE BODY shop_catalog_api AS

  -- Вспомогательная функция проверки администратора
  FUNCTION is_admin(p_user_id IN NUMBER) RETURN BOOLEAN IS
    v_role shop_users.role_name%TYPE;
  BEGIN
    SELECT role_name INTO v_role
    FROM shop_users
    WHERE user_id = p_user_id AND is_active = 'Y';
    
    RETURN v_role = 'ADMIN';
  EXCEPTION
    WHEN OTHERS THEN
      RETURN FALSE;
  END is_admin;

  -------------------------------------------------------------------
  -- Добавление автора (только администратор)
  -------------------------------------------------------------------
  PROCEDURE add_author(
    p_admin_id   IN NUMBER,
    p_full_name  IN VARCHAR2, 
    p_birth_year IN NUMBER
  ) IS
    v_full_name_clean VARCHAR2(200);
  BEGIN
    -- Проверка прав
    IF NOT is_admin(p_admin_id) THEN
      RAISE_APPLICATION_ERROR(-20008, 'Требуются права администратора');
    END IF;
    
    -- Остальной код без изменений
    v_full_name_clean := TRIM(p_full_name);
    
    IF v_full_name_clean IS NULL OR LENGTH(v_full_name_clean) < 2 THEN
      RAISE_APPLICATION_ERROR(-20001, 'Имя автора не может быть пустым и должно содержать минимум 2 символа');
    END IF;
    
    IF p_birth_year IS NULL OR p_birth_year < 0 OR p_birth_year > EXTRACT(YEAR FROM SYSDATE) THEN
      RAISE_APPLICATION_ERROR(-20002, 'Некорректный год рождения');
    END IF;
    
    DECLARE
      v_exists NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_exists
      FROM authors
      WHERE UPPER(TRIM(full_name)) = UPPER(v_full_name_clean);
      
      IF v_exists > 0 THEN
        RAISE_APPLICATION_ERROR(-20003, 'Автор с таким именем уже существует');
      END IF;
    END;
    
    INSERT INTO authors(full_name, birth_year)
    VALUES (v_full_name_clean, p_birth_year);
    
    COMMIT;
    
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20004, 'Автор с таким именем уже существует');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20005, 'Ошибка при добавлении автора: ' || SQLERRM);
  END add_author;

  -------------------------------------------------------------------
  -- Удаление автора (только администратор)
  -------------------------------------------------------------------
  PROCEDURE delete_author(
    p_admin_id  IN NUMBER,
    p_author_id IN NUMBER
  ) IS
    v_books_count NUMBER;
    v_exists NUMBER;
  BEGIN
    -- Проверка прав
    IF NOT is_admin(p_admin_id) THEN
      RAISE_APPLICATION_ERROR(-20018, 'Требуются права администратора');
    END IF;
    
    -- Остальной код без изменений
    IF p_author_id IS NULL OR p_author_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20011, 'ID автора должен быть положительным числом');
    END IF;
    
    SELECT COUNT(*) INTO v_exists
    FROM authors
    WHERE author_id = p_author_id;
    
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20012, 'Автор не найден');
    END IF;
    
    SELECT COUNT(*) INTO v_books_count
    FROM books
    WHERE author_id = p_author_id;
    
    IF v_books_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20013, 'Нельзя удалить автора, у которого есть книги');
    END IF;
    
    DELETE FROM authors 
    WHERE author_id = p_author_id;
    
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20014, 'Автор не был удален');
    END IF;
    
    COMMIT;
    
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20015, 'Ошибка при удалении автора: ' || SQLERRM);
  END delete_author;

  -------------------------------------------------------------------
  -- Добавление книги (только администратор)
  -------------------------------------------------------------------
  PROCEDURE add_book(
    p_admin_id     IN NUMBER,
    p_title        IN VARCHAR2, 
    p_author_id    IN NUMBER, 
    p_genre_id     IN NUMBER,
    p_price        IN NUMBER, 
    p_stock_qty    IN NUMBER, 
    p_published_at IN DATE
  ) IS
    v_title_clean VARCHAR2(300);
    v_exists NUMBER;
  BEGIN
    -- Проверка прав
    IF NOT is_admin(p_admin_id) THEN
      RAISE_APPLICATION_ERROR(-20038, 'Требуются права администратора');
    END IF;
    
    -- Остальной код без изменений
    v_title_clean := TRIM(p_title);
    
    IF v_title_clean IS NULL OR LENGTH(v_title_clean) < 2 THEN
      RAISE_APPLICATION_ERROR(-20021, 'Название книги должно содержать минимум 2 символа');
    END IF;
    
    IF p_author_id IS NULL OR p_author_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20022, 'ID автора должен быть положительным числом');
    END IF;
    
    IF p_price IS NULL OR p_price < 0 THEN
      RAISE_APPLICATION_ERROR(-20023, 'Цена не может быть отрицательной');
    END IF;
    
    IF p_stock_qty IS NULL OR p_stock_qty < 0 THEN
      RAISE_APPLICATION_ERROR(-20024, 'Количество не может быть отрицательным');
    END IF;
    
    IF p_published_at IS NULL THEN
      RAISE_APPLICATION_ERROR(-20025, 'Дата публикации не может быть NULL');
    END IF;
    
    SELECT COUNT(*) INTO v_exists
    FROM authors
    WHERE author_id = p_author_id;
    
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20026, 'Автор не найден');
    END IF;
    
    IF p_genre_id IS NOT NULL THEN
      SELECT COUNT(*) INTO v_exists
      FROM genres
      WHERE genre_id = p_genre_id;
      
      IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(-20027, 'Жанр не найден');
      END IF;
    END IF;
    
    INSERT INTO books(title, author_id, genre_id, price, stock_qty, published_at)
    VALUES (v_title_clean, p_author_id, p_genre_id, p_price, p_stock_qty, p_published_at);
    
    COMMIT;
    
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20028, 'Книга с таким названием уже существует');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20029, 'Ошибка при добавлении книги: ' || SQLERRM);
  END add_book;

  -------------------------------------------------------------------
  -- Обновление книги (только администратор)
  -------------------------------------------------------------------
  PROCEDURE update_book(
    p_admin_id     IN NUMBER,
    p_book_id      IN NUMBER, 
    p_title        IN VARCHAR2, 
    p_author_id    IN NUMBER,
    p_genre_id     IN NUMBER, 
    p_price        IN NUMBER, 
    p_stock_qty    IN NUMBER,
    p_published_at IN DATE
  ) IS
    v_exists NUMBER;
  BEGIN
    -- Проверка прав
    IF NOT is_admin(p_admin_id) THEN
      RAISE_APPLICATION_ERROR(-20058, 'Требуются права администратора');
    END IF;
    
    -- Остальной код без изменений
    IF p_book_id IS NULL OR p_book_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20041, 'ID книги должен быть положительным числом');
    END IF;
    
    SELECT COUNT(*) INTO v_exists
    FROM books
    WHERE book_id = p_book_id;
    
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20042, 'Книга не найдена');
    END IF;
    
    IF p_title IS NOT NULL AND LENGTH(TRIM(p_title)) < 2 THEN
      RAISE_APPLICATION_ERROR(-20043, 'Название должно содержать минимум 2 символа');
    END IF;
    
    IF p_author_id IS NOT NULL AND p_author_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20044, 'ID автора должен быть положительным числом');
    END IF;
    
    IF p_price IS NOT NULL AND p_price < 0 THEN
      RAISE_APPLICATION_ERROR(-20045, 'Цена не может быть отрицательной');
    END IF;
    
    IF p_stock_qty IS NOT NULL AND p_stock_qty < 0 THEN
      RAISE_APPLICATION_ERROR(-20046, 'Количество не может быть отрицательным');
    END IF;
    
    IF p_author_id IS NOT NULL THEN
      SELECT COUNT(*) INTO v_exists
      FROM authors
      WHERE author_id = p_author_id;
      
      IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(-20047, 'Автор не найден');
      END IF;
    END IF;
    
    IF p_genre_id IS NOT NULL THEN
      SELECT COUNT(*) INTO v_exists
      FROM genres
      WHERE genre_id = p_genre_id;
      
      IF v_exists = 0 THEN
        RAISE_APPLICATION_ERROR(-20048, 'Жанр не найден');
      END IF;
    END IF;
    
    UPDATE books
    SET title = COALESCE(TRIM(p_title), title),
        author_id = COALESCE(p_author_id, author_id),
        genre_id = p_genre_id,
        price = COALESCE(p_price, price),
        stock_qty = COALESCE(p_stock_qty, stock_qty),
        published_at = COALESCE(p_published_at, published_at)
    WHERE book_id = p_book_id;
    
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20049, 'Книга не была обновлена');
    END IF;
    
    COMMIT;
    
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20050, 'Книга с таким названием уже существует');
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20051, 'Ошибка при обновлении книги: ' || SQLERRM);
  END update_book;

  -------------------------------------------------------------------
  -- Удаление книги (только администратор)
  -------------------------------------------------------------------
  PROCEDURE delete_book(
    p_admin_id IN NUMBER,
    p_book_id IN NUMBER
  ) IS
    v_orders_count NUMBER;
    v_exists NUMBER;
  BEGIN
    -- Проверка прав
    IF NOT is_admin(p_admin_id) THEN
      RAISE_APPLICATION_ERROR(-20078, 'Требуются права администратора');
    END IF;
    
    -- Остальной код без изменений
    IF p_book_id IS NULL OR p_book_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20061, 'ID книги должен быть положительным числом');
    END IF;
    
    SELECT COUNT(*) INTO v_exists
    FROM books
    WHERE book_id = p_book_id;
    
    IF v_exists = 0 THEN
      RAISE_APPLICATION_ERROR(-20062, 'Книга не найдена');
    END IF;
    
    SELECT COUNT(*) INTO v_orders_count
    FROM order_items
    WHERE book_id = p_book_id;
    
    IF v_orders_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20063, 'Нельзя удалить книгу, которая есть в заказах');
    END IF;
    
    DELETE FROM cart_items WHERE book_id = p_book_id;
    
    DELETE FROM books WHERE book_id = p_book_id;
    
    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20064, 'Книга не была удалена');
    END IF;
    
    COMMIT;
    
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20065, 'Ошибка при удалении книги: ' || SQLERRM);
  END delete_book;

END shop_catalog_api;
/