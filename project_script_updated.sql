WITH monthly_user_revenue AS (
    SELECT
        DATE(DATE_TRUNC('month', payment_date)) AS payment_month,
        game_name,
        user_id,
        SUM(revenue_amount_usd) AS total_revenue
    FROM project.games_payments
    GROUP BY
        payment_month,
        game_name,
        user_id
),
revenue_timeline AS (
    SELECT
        user_id,
        game_name,
        payment_month,
        total_revenue,
        DATE(payment_month - INTERVAL '1 month') AS previous_calendar_month,
        DATE(payment_month + INTERVAL '1 month') AS next_calendar_month,
        LAG(payment_month) OVER (
            PARTITION BY user_id
            ORDER BY payment_month
        ) AS previous_month,
        LEAD(payment_month) OVER (
            PARTITION BY user_id
            ORDER BY payment_month
        ) AS next_month,
        LAG(total_revenue) OVER (
            PARTITION BY user_id
            ORDER BY payment_month
        ) AS previous_month_revenue
    FROM monthly_user_revenue
),
revenue_metrics AS (
    SELECT
        user_id,
        game_name,
        payment_month,
        total_revenue,
        previous_calendar_month,
        next_calendar_month,
        previous_month,
        next_month,
        previous_month_revenue,
        CASE
            WHEN previous_month IS NULL
                THEN total_revenue
        END AS new_mrr,
        CASE
            WHEN previous_month = previous_calendar_month
             AND total_revenue > previous_month_revenue
                THEN total_revenue - previous_month_revenue
        END AS expansion_revenue,
        CASE
            WHEN previous_month = previous_calendar_month
             AND total_revenue < previous_month_revenue
                THEN total_revenue - previous_month_revenue
        END AS contraction_revenue,
        CASE
            WHEN next_month IS NULL
              OR next_month <> next_calendar_month
                THEN total_revenue
        END AS churned_revenue,
        CASE
            WHEN next_month IS NULL
              OR next_month <> next_calendar_month
                THEN next_calendar_month
        END AS churn_month,
		case
			when previous_month  != previous_calendar_month
				and previous_month is not null
				then total_revenue
		end as back_from_churn_revenue,
		case
			when previous_month != previous_calendar_month
				and previous_month is not null
				then 1
		end as back_from_churn_users
    FROM revenue_timeline
)
SELECT
    rm.user_id,
    rm.game_name,
    rm.payment_month,
    rm.total_revenue,
    rm.new_mrr,
    rm.expansion_revenue,
    rm.contraction_revenue,
    rm.churned_revenue,
    rm.churn_month,
	rm.back_from_churn_revenue,
	rm.back_from_churn_users,
    gpu.language,
    gpu.has_older_device_model,
    gpu.age
FROM revenue_metrics rm
LEFT JOIN project.games_paid_users gpu
    ON rm.user_id = gpu.user_id