package com.example.tabtest;

import android.app.Activity;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.os.Bundle;
import android.os.Handler;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

public class MainActivity extends Activity {
    private int count = 0;
    private TextView fpsText;
    private BallView ball;
    private final Handler fpsHandler = new Handler();
    private final Runnable fpsUpdater = new Runnable() {
        @Override
        public void run() {
            if (fpsText != null && ball != null) {
                fpsText.setText("FPS: " + ball.consumeFrames());
                fpsHandler.postDelayed(this, 1000);
            }
        }
    };

    static class BallView extends View {
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Handler animationHandler = new Handler();
        private float x = 100;
        private float y = 100;
        private float dx = 9;
        private float dy = 7;
        private int frames;
        private final Runnable animation = new Runnable() {
            @Override
            public void run() {
                invalidate();
                animationHandler.postDelayed(this, 16);
            }
        };

        BallView(Context context) {
            super(context);
            paint.setColor(Color.rgb(33, 150, 243));
        }

        @Override
        protected void onAttachedToWindow() {
            super.onAttachedToWindow();
            animationHandler.post(animation);
        }

        @Override
        protected void onDetachedFromWindow() {
            animationHandler.removeCallbacks(animation);
            super.onDetachedFromWindow();
        }

        @Override
        protected void onDraw(Canvas canvas) {
            super.onDraw(canvas);
            x += dx;
            y += dy;

            if (x < 40 || x > getWidth() - 40) dx = -dx;
            if (y < 40 || y > getHeight() - 40) dy = -dy;

            canvas.drawCircle(x, y, 40, paint);
            frames++;
        }

        int consumeFrames() {
            int result = frames;
            frames = 0;
            return result;
        }
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER_HORIZONTAL);
        root.setPadding(32, 32, 32, 32);

        TextView title = new TextView(this);
        title.setText("Samsung Galaxy Tab 10.1 Test");
        title.setTextSize(28);
        root.addView(title);

        fpsText = new TextView(this);
        fpsText.setText("FPS: ...");
        fpsText.setTextSize(20);
        root.addView(fpsText);

        final Button button = new Button(this);
        button.setText("Toques: 0");
        button.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View view) {
                count++;
                button.setText("Toques: " + count);
            }
        });
        root.addView(button);

        ball = new BallView(this);
        root.addView(ball, new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f));

        setContentView(root);
    }

    @Override
    protected void onResume() {
        super.onResume();
        fpsHandler.postDelayed(fpsUpdater, 1000);
    }

    @Override
    protected void onPause() {
        fpsHandler.removeCallbacks(fpsUpdater);
        super.onPause();
    }
}
