create database amazon;
use amazonecommerce;

create table customers(
CustomerID INT PRIMARY KEY,
Customer_Age int not null,
Customer_Gender varchar(10) not null
);
select * from orders;

create table orders(
OrderID int  primary key,
OrderDate date not null,
Delivery_Date date,
CustomerID int not null,
Location varchar(100),
Zone varchar(50),
Delivery_Type varchar(50),
Product_Category varchar(100),
SubCategory varchar(100),
Product varchar(500),
Unit_Price decimal(10,2),
Shipping_Fee int,
Order_Quantity decimal(10,2),
Sale_Price decimal(10,2) not null,
Status varchar(50) not null,
Reason varchar(200),
Rating int
);
14 ]-- Identify the top 5 most valuable customers using a composite score that   combines three key metrics: (SQL)
1. Total Revenue (50% weight): The total amount of money spent by the customer.
2. Order Frequency (30% weight): The number of orders placed by the customer, indicating their loyalty and engagement.
3. Average Order Value (20% weight): The average value of each order placed by the customer, reflecting the typical transaction size.


SELECT 
    ROW_NUMBER() OVER (ORDER BY Composite_Score DESC)   AS `Rank`,
    CustomerID,
    `Customer Age`,
    `Customer Gender`,
    Total_Revenue,
    Order_Frequency,
    Avg_Order_Value,
    Composite_Score,
    CASE
        WHEN Composite_Score >= 0.80 THEN '💎 Platinum'
        WHEN Composite_Score >= 0.60 THEN '🥇 Gold'
        WHEN Composite_Score >= 0.40 THEN '🥈 Silver'
        ELSE                              '🥉 Bronze'
    END         AS Customer_Tier
FROM (
    SELECT 
        cm.CustomerID,
        cm.`Customer Age`,
        cm.`Customer Gender`,
        cm.Total_Revenue,
        cm.Order_Frequency,
        cm.Avg_Order_Value,
        ROUND(
            COALESCE((cm.Total_Revenue   - mm.min_rev)  / NULLIF(mm.max_rev  - mm.min_rev,  0), 0) * 0.50 +
            COALESCE((cm.Order_Frequency - mm.min_freq) / NULLIF(mm.max_freq - mm.min_freq, 0), 0) * 0.30 +
            COALESCE((cm.Avg_Order_Value - mm.min_aov)  / NULLIF(mm.max_aov  - mm.min_aov,  0), 0) * 0.20
        , 4)                                            AS Composite_Score
    FROM (
        SELECT 
            c.CustomerID,
            c.`Customer Age`,
            c.`Customer Gender`,
            ROUND(SUM(COALESCE(`Sale Price`, 0)), 2)    AS Total_Revenue,
            COUNT(o.OrderID)                            AS Order_Frequency,
            ROUND(AVG(COALESCE(`Sale Price`, 0)), 2)    AS Avg_Order_Value
        FROM customers c
        JOIN orders o ON c.CustomerID = o.CustomerID
        WHERE o.Status NOT IN ('Cancelled', 'Returned')
          AND STR_TO_DATE(o.OrderDate, '%d/%m/%Y') IS NOT NULL
        GROUP BY 
            c.CustomerID,
            c.`Customer Age`,
            c.`Customer Gender`
    ) AS cm
    CROSS JOIN (
        SELECT 
            MIN(Total_Revenue)    AS min_rev,
            MAX(Total_Revenue)    AS max_rev,
            MIN(Order_Frequency)  AS min_freq,
            MAX(Order_Frequency)  AS max_freq,
            MIN(Avg_Order_Value)  AS min_aov,
            MAX(Avg_Order_Value)  AS max_aov
        FROM (
            SELECT 
                c2.CustomerID,
                ROUND(SUM(COALESCE(`Sale Price`, 0)), 2)  AS Total_Revenue,
                COUNT(o2.OrderID)                         AS Order_Frequency,
                ROUND(AVG(COALESCE(`Sale Price`, 0)), 2)  AS Avg_Order_Value
            FROM customers c2
            JOIN orders o2 ON c2.CustomerID = o2.CustomerID
            WHERE o2.Status NOT IN ('Cancelled', 'Returned')
              AND STR_TO_DATE(o2.OrderDate, '%d/%m/%Y') IS NOT NULL
            GROUP BY c2.CustomerID
        ) AS t
    ) AS mm
) AS final_score
ORDER BY Composite_Score DESC
LIMIT 5;


15]-- Calculate the month-over-month growth rate in total revenue across the entire dataset. (SQL)

WITH monthly_revenue AS (
    SELECT 
        YEAR(STR_TO_DATE(OrderDate, '%d/%m/%Y'))                AS `Year`,
        MONTH(STR_TO_DATE(OrderDate, '%d/%m/%Y'))               AS `Month`,
        DATE_FORMAT(STR_TO_DATE(OrderDate, '%d/%m/%Y'),'%b %Y') AS Month_Name,
        SUM(COALESCE(`Sale Price`, 0))                          AS Total_Revenue
    FROM orders
    WHERE Status NOT IN ('Cancelled', 'Returned')
      AND STR_TO_DATE(OrderDate, '%d/%m/%Y') IS NOT NULL
    GROUP BY 
        YEAR(STR_TO_DATE(OrderDate, '%d/%m/%Y')),
        MONTH(STR_TO_DATE(OrderDate, '%d/%m/%Y')),
        DATE_FORMAT(STR_TO_DATE(OrderDate, '%d/%m/%Y'),'%b %Y')
),

mom_growth AS (
    SELECT 
        `Year`,
        `Month`,
        Month_Name,
        Total_Revenue,
        LAG(Total_Revenue) OVER (
            ORDER BY `Year`, `Month`
        )                                                        AS Prev_Month_Revenue,
        ROUND(
            (Total_Revenue - LAG(Total_Revenue) OVER (
                ORDER BY `Year`, `Month`
            )) /
            NULLIF(LAG(Total_Revenue) OVER (
                ORDER BY `Year`, `Month`
            ), 0) * 100
        , 2)                                                     AS MoM_Growth_Rate
    FROM monthly_revenue
)

SELECT 
    Month_Name,
    ROUND(Total_Revenue, 2)                                      AS Total_Revenue,
    ROUND(Prev_Month_Revenue, 2)                                 AS Prev_Month_Revenue,
    CASE 
        WHEN MoM_Growth_Rate IS NULL THEN 'N/A (First Month)'
        WHEN MoM_Growth_Rate > 0 
            THEN CONCAT('▲ ', MoM_Growth_Rate, '%')
        WHEN MoM_Growth_Rate < 0 
            THEN CONCAT('▼ ', MoM_Growth_Rate, '%')
        ELSE '— No Change'
    END                                                          AS MoM_Growth_Rate,
    CASE
        WHEN MoM_Growth_Rate IS NULL THEN '⚪ First Month'
        WHEN MoM_Growth_Rate >= 20   THEN '🚀 Strong Growth'
        WHEN MoM_Growth_Rate >= 5    THEN '📈 Moderate Growth'
        WHEN MoM_Growth_Rate >= 0    THEN '✔ Slight Growth'
        WHEN MoM_Growth_Rate >= -10  THEN '📉 Slight Decline'
        ELSE                              '⚠ Strong Decline'
    END                                                          AS Revenue_Trend
FROM mom_growth
ORDER BY `Year`, `Month`;


16]-- Calculate the rolling 3-month average revenue for each product category. (SQL)



WITH monthly_category_revenue AS (
    SELECT 
        distinct `Product Category`,
        YEAR(STR_TO_DATE(OrderDate, '%d/%m/%Y'))                AS `Year`,
        MONTH(STR_TO_DATE(OrderDate, '%d/%m/%Y'))               AS `Month`,
        DATE_FORMAT(STR_TO_DATE(OrderDate, '%d/%m/%Y'),'%b %Y') AS Month_Name,
        SUM(COALESCE(`Sale Price`, 0))                          AS Total_Revenue
    FROM orders
    WHERE Status NOT IN ('Cancelled', 'Returned')
        AND `Product Category` IS NOT NULL
        AND OrderDate IS NOT NULL
    GROUP BY 
        `Product Category`,
        YEAR(STR_TO_DATE(OrderDate, '%d/%m/%Y')),
        MONTH(STR_TO_DATE(OrderDate, '%d/%m/%Y')),
        DATE_FORMAT(STR_TO_DATE(OrderDate, '%d/%m/%Y'),'%b %Y')
),

rolling_avg AS (
    SELECT 
        `Product Category`,
        `Year`,
        `Month`,
        Month_Name,
        ROUND(Total_Revenue, 2)            AS Monthly_Revenue,
        ROUND(AVG(Total_Revenue) OVER (
            PARTITION BY `Product Category`
            ORDER BY `Year`, `Month`
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ), 2)                              AS Rolling_3Month_Avg,
        COUNT(*) OVER (
            PARTITION BY `Product Category`
            ORDER BY `Year`, `Month`
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        )                                  AS Months_In_Window
    FROM monthly_category_revenue
)

SELECT 
     `Product Category`,
    Month_Name,
    Monthly_Revenue,
    COALESCE(Rolling_3Month_Avg, Monthly_Revenue)  AS Rolling_3Month_Avg,
    CASE 
        WHEN Months_In_Window = 1 THEN '⚠ 1 month only'
        WHEN Months_In_Window = 2 THEN '⚠ 2 month avg'
        WHEN Months_In_Window = 3 THEN '✔ Full 3 month avg'
    END                                            AS Window_Status
FROM rolling_avg
ORDER BY `Product Category`, `Year`, `Month`;

17]-- Update the orders table to apply a 15% discount on the `Sale Price` for orders placed by customers who have made at least 10 orders. (SQL)

-- Disable safe mode
SET SQL_SAFE_UPDATES = 0;

UPDATE orders
SET `Sale Price` = ROUND(`Sale Price` * 0.85, 2)
WHERE CustomerID IN (
    SELECT CustomerID
    FROM (
        SELECT CustomerID
        FROM orders
        WHERE Status NOT IN ('Cancelled', 'Returned')
        GROUP BY CustomerID
        HAVING COUNT(OrderID) >= 10
    ) AS eligible_customers
);

-- Re-enable safe mode after update
SET SQL_SAFE_UPDATES = 1


18]-- Calculate the average number of days between consecutive orders for customers who have placed at least five orders. (SQL)

SELECT 
    coalesce(ROUND(AVG(DATEDIFF(
        CAST(CONCAT(SUBSTRING('Delivery Date',7,4),'-',
             SUBSTRING('Delivery Date',4,2),'-',
             SUBSTRING('Delivery Date',1,2)) AS DATE),
        CAST(CONCAT(SUBSTRING(OrderDate,7,4),'-',
             SUBSTRING(OrderDate,4,2),'-',
             SUBSTRING(OrderDate,1,2)) AS DATE)
    )), 0),"")                              AS Avg_Delivery_Days
FROM orders
WHERE 'Delivery Date' IS NOT NULL
  AND OrderDate     IS NOT NULL;



19]-- Identify customers who have generated revenue that is more than 30% higher than the average revenue per customer. (SQL)


WITH customer_revenue AS (
    SELECT 
        c.CustomerID,
        c.`Customer Age`,
        c.`Customer Gender`,
        SUM(COALESCE(`Sale Price`, 0))       AS Total_Revenue,
        COUNT(o.OrderID)                     AS Total_Orders,
        ROUND(AVG(`Sale Price`), 2)          AS Avg_Order_Value
    FROM customers c
    JOIN orders o ON c.CustomerID = o.CustomerID
    WHERE o.Status NOT IN ('Cancelled', 'Returned')
      AND STR_TO_DATE(o.OrderDate, '%d/%m/%Y') IS NOT NULL
    GROUP BY c.CustomerID, c.`Customer Age`, c.`Customer Gender`
),

avg_revenue AS (
    SELECT 
        ROUND(AVG(Total_Revenue), 2)         AS Avg_Revenue_Per_Customer,
        ROUND(AVG(Total_Revenue) * 1.30, 2)  AS Threshold_130_Percent
    FROM customer_revenue
)

SELECT 
    cr.CustomerID,
    cr.`Customer Age`,
    cr.`Customer Gender`,
    cr.Total_Orders,
    ROUND(cr.Total_Revenue, 2)               AS Total_Revenue,
    ar.Avg_Revenue_Per_Customer,
    ar.Threshold_130_Percent,
    ROUND(cr.Avg_Order_Value, 2)             AS Avg_Order_Value,
    ROUND(
        ((cr.Total_Revenue - ar.Avg_Revenue_Per_Customer) 
        / ar.Avg_Revenue_Per_Customer) * 100
    , 2)                                     AS Pct_Above_Average,
    CASE
        WHEN cr.Total_Revenue >= ar.Avg_Revenue_Per_Customer * 2.00 THEN '💎 Platinum'
        WHEN cr.Total_Revenue >= ar.Avg_Revenue_Per_Customer * 1.60 THEN '🥇 Gold'
        WHEN cr.Total_Revenue >= ar.Avg_Revenue_Per_Customer * 1.30 THEN '🥈 Silver'
    END                                      AS Customer_Tier
FROM customer_revenue cr
CROSS JOIN avg_revenue ar
WHERE cr.Total_Revenue > ar.Threshold_130_Percent
ORDER BY cr.Total_Revenue DESC;

20]-- Determine the top 3 product categories that have shown the highest increase in sales over the past year compared to the previous year. (SQL)

WITH yearly_sales AS (
    SELECT 
        `Product Category`,
        YEAR(STR_TO_DATE(OrderDate, '%d/%m/%Y'))         AS Sale_Year,
        SUM(COALESCE(`Sale Price`, 0))                   AS Total_Revenue
    FROM orders
    WHERE Status NOT IN ('Cancelled', 'Returned')
      AND STR_TO_DATE(OrderDate, '%d/%m/%Y') IS NOT NULL
      AND `Product Category` IS NOT NULL
    GROUP BY 
        `Product Category`,
        YEAR(STR_TO_DATE(OrderDate, '%d/%m/%Y'))
),

year_comparison AS (
    SELECT 
        curr.`Product Category`,
        curr.Sale_Year                                   AS Current_Year,
        prev.Sale_Year                                   AS Previous_Year,
        ROUND(curr.Total_Revenue, 2)                     AS Current_Year_Revenue,
        ROUND(prev.Total_Revenue, 2)                     AS Previous_Year_Revenue,
        ROUND(curr.Total_Revenue - prev.Total_Revenue, 2) AS Revenue_Increase,
        ROUND(
            ((curr.Total_Revenue - prev.Total_Revenue) 
            / NULLIF(prev.Total_Revenue, 0)) * 100
        , 2)                                             AS Growth_Rate_Pct
    FROM yearly_sales curr
    JOIN yearly_sales prev
        ON  curr.`Product Category` = prev.`Product Category`
        AND curr.Sale_Year = prev.Sale_Year + 1
),

ranked AS (
    SELECT 
        `Product Category`,
        Current_Year,
        Previous_Year,
        Current_Year_Revenue,
        Previous_Year_Revenue,
        Revenue_Increase,
        Growth_Rate_Pct,
        RANK() OVER (
            PARTITION BY Current_Year
            ORDER BY Revenue_Increase DESC
        )                                                AS `Rank`
    FROM year_comparison
)

SELECT 
    `Rank`,
    `Product Category`,
    Current_Year,
    Previous_Year,
    Previous_Year_Revenue,
    Current_Year_Revenue,
    Revenue_Increase,
    CONCAT(
        CASE 
            WHEN Growth_Rate_Pct > 0 THEN '▲ '
            WHEN Growth_Rate_Pct < 0 THEN '▼ '
            ELSE '— '
        END,
        ABS(Growth_Rate_Pct), '%'
    )                                                    AS Growth_Rate
FROM ranked
WHERE `Rank` <= 3
ORDER BY Current_Year DESC, `Rank` ASC;


