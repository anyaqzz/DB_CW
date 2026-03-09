create or replace PACKAGE shop_import_export_api AS
  -- Импорт (только для администраторов)
  PROCEDURE import_authors(p_admin_id IN NUMBER, p_json IN CLOB);
  PROCEDURE import_books(p_admin_id IN NUMBER, p_json IN CLOB);
  PROCEDURE import_genres(p_admin_id IN NUMBER, p_json IN CLOB);
  
  -- Экспорт (публичный)
  FUNCTION export_books RETURN CLOB;
  FUNCTION export_authors RETURN CLOB;
  FUNCTION export_genres RETURN CLOB;
  
  -- Экспорт заказов (только для администраторов)
  FUNCTION export_orders(p_admin_id IN NUMBER, p_date_from IN DATE DEFAULT NULL, 
                         p_date_to IN DATE DEFAULT NULL) RETURN CLOB;
END shop_import_export_api;
/

create or replace PACKAGE BODY shop_import_export_api AS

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
  -- Импорт авторов из JSON (только администратор)
  -------------------------------------------------------------------
  PROCEDURE import_authors(
    p_admin_id IN NUMBER,
    p_json     IN CLOB
  ) IS
  BEGIN
    -- Проверка прав
    IF NOT is_admin(p_admin_id) THEN
      RAISE_APPLICATION_ERROR(-20104, 'Требуются права администратора');
    END IF;
    
    IF p_json IS NULL THEN
      RAISE_APPLICATION_ERROR(-20101, 'JSON не может быть пустым');
    END IF;
    
    BEGIN
      INSERT INTO authors(author_id, full_name, birth_year)
      SELECT seq_authors.NEXTVAL, full_name, birth_year
      FROM json_table(p_json, '$[*]'
        COLUMNS (
          full_name  VARCHAR2(200) PATH '$.full_name',
          birth_year NUMBER        PATH '$.birth_year'
        ));
      
      COMMIT;
      
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20102, 'Некоторые авторы уже существуют');
      WHEN OTHERS THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20103, 'Ошибка импорта авторов: ' || SQLERRM);
    END;
  END import_authors;

  -------------------------------------------------------------------
  -- Импорт книг из JSON (только администратор)
  -------------------------------------------------------------------
  PROCEDURE import_books(
    p_admin_id IN NUMBER,
    p_json     IN CLOB
  ) IS
  BEGIN
    -- Проверка прав
    IF NOT is_admin(p_admin_id) THEN
      RAISE_APPLICATION_ERROR(-20114, 'Требуются права администратора');
    END IF;
    
    IF p_json IS NULL THEN
      RAISE_APPLICATION_ERROR(-20111, 'JSON не может быть пустым');
    END IF;
    
    BEGIN
      INSERT INTO books(book_id, title, author_id, genre_id, price, stock_qty, published_at)
      SELECT seq_books.NEXTVAL, 
             title, 
             author_id, 
             genre_id, 
             price, 
             stock_qty,
             COALESCE(TO_DATE(published_at, 'YYYY-MM-DD'), SYSDATE)
      FROM json_table(p_json, '$[*]'
        COLUMNS (
          title        VARCHAR2(300) PATH '$.title',
          author_id    NUMBER        PATH '$.author_id',
          genre_id     NUMBER        PATH '$.genre_id',
          price        NUMBER        PATH '$.price',
          stock_qty    NUMBER        PATH '$.stock_qty',
          published_at VARCHAR2(20)  PATH '$.published_at'
        ));
      
      COMMIT;
      
    EXCEPTION
      WHEN OTHERS THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20112, 'Ошибка импорта книг: ' || SQLERRM);
    END;
  END import_books;

  -------------------------------------------------------------------
  -- Импорт жанров из JSON (только администратор)
  -------------------------------------------------------------------
  PROCEDURE import_genres(
    p_admin_id IN NUMBER,
    p_json     IN CLOB
  ) IS
  BEGIN
    -- Проверка прав
    IF NOT is_admin(p_admin_id) THEN
      RAISE_APPLICATION_ERROR(-20124, 'Требуются права администратора');
    END IF;
    
    IF p_json IS NULL THEN
      RAISE_APPLICATION_ERROR(-20121, 'JSON не может быть пустым');
    END IF;
    
    BEGIN
      INSERT INTO genres(genre_id, name)
      SELECT seq_genres.NEXTVAL, name
      FROM json_table(p_json, '$[*]'
        COLUMNS (
          name VARCHAR2(200) PATH '$.name'
        ));
      
      COMMIT;
      
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20122, 'Некоторые жанры уже существуют');
      WHEN OTHERS THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20123, 'Ошибка импорта жанров: ' || SQLERRM);
    END;
  END import_genres;

  -------------------------------------------------------------------
  -- Экспорт книг в JSON (всем)
  -------------------------------------------------------------------
  FUNCTION export_books RETURN CLOB IS
    v_json CLOB;
  BEGIN
    BEGIN
      SELECT json_arrayagg(
               json_object(
                 'book_id'      VALUE book_id,
                 'title'        VALUE title,
                 'author_id'    VALUE author_id,
                 'genre_id'     VALUE genre_id,
                 'price'        VALUE price,
                 'stock_qty'    VALUE stock_qty,
                 'published_at' VALUE TO_CHAR(published_at, 'YYYY-MM-DD')
               )
             RETURNING CLOB)
      INTO v_json
      FROM books;
      
      RETURN NVL(v_json, '[]');
      
    EXCEPTION
      WHEN OTHERS THEN
        RETURN '[]';
    END;
  END export_books;

  -------------------------------------------------------------------
  -- Экспорт авторов в JSON (всем)
  -------------------------------------------------------------------
  FUNCTION export_authors RETURN CLOB IS
    v_json CLOB;
  BEGIN
    BEGIN
      SELECT json_arrayagg(
               json_object(
                 'author_id'  VALUE author_id,
                 'full_name'  VALUE full_name,
                 'birth_year' VALUE birth_year
               )
             RETURNING CLOB)
      INTO v_json
      FROM authors;
      
      RETURN NVL(v_json, '[]');
      
    EXCEPTION
      WHEN OTHERS THEN
        RETURN '[]';
    END;
  END export_authors;

  -------------------------------------------------------------------
  -- Экспорт жанров в JSON (всем)
  -------------------------------------------------------------------
  FUNCTION export_genres RETURN CLOB IS
    v_json CLOB;
  BEGIN
    BEGIN
      SELECT json_arrayagg(
               json_object(
                 'genre_id' VALUE genre_id,
                 'name'     VALUE name
               )
             RETURNING CLOB)
      INTO v_json
      FROM genres;
      
      RETURN NVL(v_json, '[]');
      
    EXCEPTION
      WHEN OTHERS THEN
        RETURN '[]';
    END;
  END export_genres;

  -------------------------------------------------------------------
  -- Экспорт заказов в JSON (только администратор)
  -------------------------------------------------------------------
  FUNCTION export_orders(
    p_admin_id   IN NUMBER,
    p_date_from IN DATE DEFAULT NULL, 
    p_date_to   IN DATE DEFAULT NULL
  ) RETURN CLOB IS
    v_json CLOB;
  BEGIN
    -- Проверка прав
    IF NOT is_admin(p_admin_id) THEN
      RETURN '{"error": "Требуются права администратора"}';
    END IF;
    
    IF p_date_from IS NOT NULL AND p_date_to IS NOT NULL 
       AND p_date_from > p_date_to THEN
      RAISE_APPLICATION_ERROR(-20161, 'Дата начала не может быть больше даты окончания');
    END IF;
    
    BEGIN
      SELECT json_arrayagg(
               json_object(
                 'order_id'   VALUE order_id,
                 'user_id'    VALUE user_id,
                 'status'     VALUE status,
                 'created_at' VALUE TO_CHAR(created_at, 'YYYY-MM-DD"T"HH24:MI:SS')
               )
             RETURNING CLOB)
      INTO v_json
      FROM orders
     WHERE (p_date_from IS NULL OR created_at >= p_date_from)
       AND (p_date_to   IS NULL OR created_at <= p_date_to);
      
      RETURN NVL(v_json, '[]');
      
    EXCEPTION
      WHEN OTHERS THEN
        RETURN '[]';
    END;
  END export_orders;

END shop_import_export_api;
/