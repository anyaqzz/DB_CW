create or replace PACKAGE shop_users_security_api AUTHID DEFINER AS
  FUNCTION shop_users_auth(p_login IN VARCHAR2, p_password IN VARCHAR2) RETURN NUMBER;
  FUNCTION get_user_id_by_login(p_login IN VARCHAR2) RETURN NUMBER;
  FUNCTION get_user_role(p_user_id IN NUMBER) RETURN VARCHAR2;
END shop_users_security_api;
/

create or replace PACKAGE BODY shop_users_security_api AS

  -------------------------------------------------------------------
  -- Аутентификация пользователя
  -------------------------------------------------------------------
  FUNCTION shop_users_auth(
    p_login    IN VARCHAR2, 
    p_password IN VARCHAR2
  ) RETURN NUMBER IS
    v_count NUMBER;
  BEGIN
    -- Базовая валидация
    IF p_login IS NULL OR LENGTH(TRIM(p_login)) = 0 THEN
      RAISE_APPLICATION_ERROR(-20301, 'Логин не может быть пустым');
    END IF;
    
    IF p_password IS NULL OR LENGTH(TRIM(p_password)) = 0 THEN
      RAISE_APPLICATION_ERROR(-20302, 'Пароль не может быть пустым');
    END IF;
    
    -- Основной запрос
    BEGIN
      SELECT COUNT(*)
      INTO v_count
      FROM shop_users
      WHERE UPPER(login) = UPPER(p_login)
        AND password = p_password
        AND is_active = 'Y';
      
      RETURN CASE WHEN v_count > 0 THEN 1 ELSE 0 END;
      
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN 0;
      WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20303, 'Ошибка аутентификации: ' || SQLERRM);
    END;
    
  END shop_users_auth;

  -------------------------------------------------------------------
  -- Получение ID пользователя по логину
  -------------------------------------------------------------------
  FUNCTION get_user_id_by_login(
    p_login IN VARCHAR2
  ) RETURN NUMBER IS
    v_id shop_users.user_id%TYPE;
  BEGIN
    -- Валидация
    IF p_login IS NULL OR LENGTH(TRIM(p_login)) = 0 THEN
      RAISE_APPLICATION_ERROR(-20311, 'Логин не может быть пустым');
    END IF;
    
    -- Получение ID
    BEGIN
      SELECT user_id
      INTO v_id
      FROM shop_users
      WHERE UPPER(login) = UPPER(p_login);
      
      RETURN v_id;
      
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20312, 'Пользователь с логином "' || p_login || '" не найден');
      WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20313, 'Найдено несколько пользователей с логином "' || p_login || '"');
      WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20314, 'Ошибка поиска пользователя: ' || SQLERRM);
    END;
    
  END get_user_id_by_login;

  -------------------------------------------------------------------
  -- Получение роли пользователя
  -------------------------------------------------------------------
  FUNCTION get_user_role(
    p_user_id IN NUMBER
  ) RETURN VARCHAR2 IS
    v_role shop_users.role_name%TYPE;
  BEGIN
    -- Валидация
    IF p_user_id IS NULL OR p_user_id <= 0 THEN
      RAISE_APPLICATION_ERROR(-20321, 'ID пользователя должен быть положительным числом');
    END IF;
    
    -- Получение роли
    BEGIN
      SELECT role_name
      INTO v_role
      FROM shop_users
      WHERE user_id = p_user_id
        AND is_active = 'Y';
      
      RETURN v_role;
      
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20322, 'Пользователь с ID=' || p_user_id || ' не найден или заблокирован');
      WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20323, 'Ошибка получения роли: ' || SQLERRM);
    END;
    
  END get_user_role;

END shop_users_security_api;
/