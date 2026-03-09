  CREATE OR REPLACE FORCE EDITIONABLE VIEW "VW_ANALYTICS" ("USER_ID", "LOGIN", "ORDERS_COUNT", "AVG_ORDER_SUM", "POPULAR_GENRE") AS 
  SELECT u.user_id,
       u.login,
       COUNT(DISTINCT o.order_id) AS orders_count,
       AVG(order_sum)             AS avg_order_sum,
       g.name                     AS popular_genre
  FROM shop_users u
  LEFT JOIN orders o ON u.user_id = o.user_id
  LEFT JOIN (
       SELECT oi.order_id,
              SUM(oi.qty * oi.price_at_time) AS order_sum
         FROM order_items oi
        GROUP BY oi.order_id
  ) sums ON o.order_id = sums.order_id
  LEFT JOIN order_items oi ON o.order_id = oi.order_id
  LEFT JOIN books b ON oi.book_id = b.book_id
  LEFT JOIN genres g ON b.genre_id = g.genre_id
 GROUP BY u.user_id, u.login, g.name;
 
   CREATE OR REPLACE FORCE EDITIONABLE VIEW "VW_BOOKS" ("BOOK_ID", "TITLE", "AUTHOR_NAME", "GENRE_NAME", "PRICE", "STOCK_QTY", "PUBLISHED_AT") AS 
  SELECT b.book_id,
       b.title,
       a.full_name AS author_name,
       g.name      AS genre_name,
       b.price,
       b.stock_qty,
       b.published_at
  FROM books b
  JOIN authors a ON b.author_id = a.author_id
  LEFT JOIN genres g ON b.genre_id = g.genre_id;
  
    CREATE OR REPLACE FORCE EDITIONABLE VIEW "VW_ORDERS" ("ORDER_ID", "USER_ID", "STATUS", "CREATED_AT", "UPDATED_AT", "ITEM_ID", "BOOK_ID", "TITLE", "QTY", "PRICE_AT_TIME", "ITEM_TOTAL") AS 
  SELECT o.order_id,
       o.user_id,
       o.status,
       o.created_at,
       o.updated_at,
       i.item_id,
       i.book_id,
       b.title,
       i.qty,
       i.price_at_time,
       (i.qty * i.price_at_time) AS item_total
  FROM orders o
  JOIN order_items i ON o.order_id = i.order_id
  JOIN books b ON i.book_id = b.book_id;
  
    CREATE OR REPLACE FORCE EDITIONABLE VIEW "VW_ORDERS" ("ORDER_ID", "USER_ID", "STATUS", "CREATED_AT", "UPDATED_AT", "ITEM_ID", "BOOK_ID", "TITLE", "QTY", "PRICE_AT_TIME", "ITEM_TOTAL") AS 
  SELECT o.order_id,
       o.user_id,
       o.status,
       o.created_at,
       o.updated_at,
       i.item_id,
       i.book_id,
       b.title,
       i.qty,
       i.price_at_time,
       (i.qty * i.price_at_time) AS item_total
  FROM orders o
  JOIN order_items i ON o.order_id = i.order_id
  JOIN books b ON i.book_id = b.book_id;