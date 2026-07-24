//+------------------------------------------------------------------+
//| OTT Advanced Indicator - Complete All-In-One FINAL FIXED            |
//| Multi-Filter Trading Indicator with Full Signal Generation       |
//+------------------------------------------------------------------+

#property copyright "OTT Trading System"
#property link      "https://github.com/quoccuongth1986-cyber"
#property version   "1.0"
#property strict
#property indicator_chart_window
#property indicator_buffers 6
#property indicator_plots 3

// ============ Input Parameters ============
input int EMA50_Period = 50;
input int EMA200_Period = 200;
input double Sideway_Threshold = 0.005;
input double ATR_MinPercent = 0.01;
input double ADX_Min = 25;
input double ADX_Weak = 20;
input int VMA_Period = 34;
input int CMO_Period = 9;
input int Stoch_K = 5;
input int Stoch_D = 3;
input bool ShowDashboard = true;
input bool ShowAlerts = true;

// ============ Indicator Buffers ============
double EMA50_Buffer[];
double EMA200_Buffer[];
double OTT_Buffer[];
double Signal_Buffer[];
double Alert_Buffer[];
double Trend_Buffer[];

// ============ Global Variables ============
enum TREND_DIRECTION { UPTREND, DOWNTREND, SIDEWAY };
enum STOCH_SIGNAL { STOCH_BUY, STOCH_SELL, STOCH_NEUTRAL };
enum TRADING_SIGNAL { SIGNAL_BUY, SIGNAL_SELL, SIGNAL_NEUTRAL };
enum CANDLE_TYPE { BULLISH, BEARISH, NEUTRAL };

int handle_ADX = INVALID_HANDLE;
int handle_Stoch = INVALID_HANDLE;

// ============ OnInit ============
int OnInit()
{
    // Initialize handles
    handle_ADX = iADX(Symbol(), Period(), 14);
    handle_Stoch = iStochastic(Symbol(), Period(), Stoch_K, Stoch_D, 1, MODE_SMA, STO_LOWHIGH);
    
    if (handle_ADX == INVALID_HANDLE || handle_Stoch == INVALID_HANDLE)
        return INIT_FAILED;
    
    // Initialize buffers
    SetIndexBuffer(0, EMA50_Buffer, INDICATOR_DATA);
    SetIndexBuffer(1, EMA200_Buffer, INDICATOR_DATA);
    SetIndexBuffer(2, OTT_Buffer, INDICATOR_DATA);
    SetIndexBuffer(3, Signal_Buffer, INDICATOR_DATA);
    SetIndexBuffer(4, Alert_Buffer, INDICATOR_DATA);
    SetIndexBuffer(5, Trend_Buffer, INDICATOR_DATA);
    
    ArraySetAsSeries(EMA50_Buffer, true);
    ArraySetAsSeries(EMA200_Buffer, true);
    ArraySetAsSeries(OTT_Buffer, true);
    ArraySetAsSeries(Signal_Buffer, true);
    ArraySetAsSeries(Alert_Buffer, true);
    ArraySetAsSeries(Trend_Buffer, true);
    
    // ============ Plot 0: EMA 50 ============
    PlotIndexSetString(0, PLOT_LABEL, "EMA 50");
    PlotIndexSetInteger(0, PLOT_DRAW_TYPE, DRAW_LINE);
    PlotIndexSetInteger(0, PLOT_LINE_COLOR, clrBlue);
    PlotIndexSetInteger(0, PLOT_LINE_WIDTH, 2);
    PlotIndexSetInteger(0, PLOT_LINE_STYLE, STYLE_SOLID);
    PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, 0.0);
    
    // ============ Plot 1: EMA 200 ============
    PlotIndexSetString(1, PLOT_LABEL, "EMA 200");
    PlotIndexSetInteger(1, PLOT_DRAW_TYPE, DRAW_LINE);
    PlotIndexSetInteger(1, PLOT_LINE_COLOR, clrRed);
    PlotIndexSetInteger(1, PLOT_LINE_WIDTH, 2);
    PlotIndexSetInteger(1, PLOT_LINE_STYLE, STYLE_SOLID);
    PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, 0.0);
    
    // ============ Plot 2: OTT ============
    PlotIndexSetString(2, PLOT_LABEL, "OTT (VMA)");
    PlotIndexSetInteger(2, PLOT_DRAW_TYPE, DRAW_LINE);
    PlotIndexSetInteger(2, PLOT_LINE_WIDTH, 3);
    PlotIndexSetDouble(2, PLOT_EMPTY_VALUE, 0.0);
    
    IndicatorSetString(INDICATOR_SHORTNAME, "OTT Advanced");
    IndicatorSetInteger(INDICATOR_DIGITS, (int)SymbolInfoInteger(Symbol(), SYMBOL_DIGITS));
    
    return INIT_SUCCEEDED;
}

// ============ OnCalculate ============
int OnCalculate(const int rates_total, const int prev_calculated, const datetime &time[],
                const double &open[], const double &high[], const double &low[],
                const double &close[], const long &tick_volume[],
                const long &volume[], const int &spread[])
{
    int start = prev_calculated > 0 ? prev_calculated - 1 : 0;
    
    for (int i = start; i < rates_total; i++)
    {
        // Calculate EMA 50 & EMA 200
        double ema50 = CalculateEMA(close, EMA50_Period, i, rates_total);
        double ema200 = CalculateEMA(close, EMA200_Period, i, rates_total);
        
        EMA50_Buffer[i] = ema50;
        EMA200_Buffer[i] = ema200;
        
        // Determine Trend
        TREND_DIRECTION current_trend = GetTrend(ema50, ema200, close[i]);
        Trend_Buffer[i] = (current_trend == UPTREND) ? 1 : 
                         (current_trend == DOWNTREND) ? -1 : 0;
        
        // Calculate OTT (VMA)
        double cmo = CalculateCMO(close, CMO_Period, i, rates_total);
        double vma = CalculateVMA(close, VMA_Period, cmo, i, rates_total);
        OTT_Buffer[i] = vma;
        
        // Set OTT Color based on Trend
        if (current_trend == UPTREND)
            PlotIndexSetInteger(2, PLOT_LINE_COLOR, clrLimeGreen);
        else if (current_trend == DOWNTREND)
            PlotIndexSetInteger(2, PLOT_LINE_COLOR, clrRed);
        else
            PlotIndexSetInteger(2, PLOT_LINE_COLOR, clrGray);
        
        // Generate Trading Signal
        TRADING_SIGNAL signal = GenerateSignal(i, rates_total, current_trend, close, high, low, open, volume);
        
        if (signal == SIGNAL_BUY)
        {
            Signal_Buffer[i] = low[i] - 50 * Point();
            Alert_Buffer[i] = 1;
            
            if (i == rates_total - 1 && ShowAlerts)
            {
                Alert("BUY Signal on ", Symbol(), " ", TimeToString(time[i]));
            }
        }
        else if (signal == SIGNAL_SELL)
        {
            Signal_Buffer[i] = high[i] + 50 * Point();
            Alert_Buffer[i] = -1;
            
            if (i == rates_total - 1 && ShowAlerts)
            {
                Alert("SELL Signal on ", Symbol(), " ", TimeToString(time[i]));
            }
        }
        else
        {
            Signal_Buffer[i] = EMPTY_VALUE;
            Alert_Buffer[i] = 0;
        }
    }
    
    // Draw Dashboard
    if (ShowDashboard && rates_total > 0)
        DrawDashboard(rates_total, close, high, low, open, volume);
    
    return rates_total;
}

// ============ EMA Calculation ============
double CalculateEMA(const double &src[], int period, int shift, int rates_total)
{
    if (shift >= rates_total - 1)
        return src[shift];
    
    double ema = 0;
    int sma_count = (shift + period < rates_total) ? period : rates_total - shift;
    
    for (int i = shift; i < shift + sma_count; i++)
        ema += src[i];
    
    ema /= sma_count;
    return ema;
}

// ============ CMO Calculation ============
double CalculateCMO(const double &src[], int period, int shift, int rates_total)
{
    double up = 0, down = 0;
    
    for (int i = shift; i < shift + period && i + 1 < rates_total; i++)
    {
        double diff = src[i] - src[i + 1];
        if (diff > 0)
            up += diff;
        else
            down += MathAbs(diff);
    }
    
    if ((up + down) == 0)
        return 0;
    
    return ((up - down) / (up + down)) * 100;
}

// ============ VMA Calculation ============
double CalculateVMA(const double &src[], int period, double cmo, int shift, int rates_total)
{
    double cmo_abs = MathAbs(cmo) / 100.0;
    if (cmo_abs > 1.0) cmo_abs = 1.0;
    
    double sum = 0;
    double weights = 0;
    
    for (int i = shift; i < shift + period && i < rates_total; i++)
    {
        sum += src[i] * cmo_abs;
        weights += cmo_abs;
    }
    
    return (weights > 0) ? sum / weights : src[shift];
}

// ============ ATR Calculation ============
double CalculateATR(const double &high[], const double &low[], const double &close_arr[], 
                    int period, int shift, int rates_total)
{
    double atr = 0;
    int count = 0;
    
    for (int i = shift; i < shift + period && i + 1 < rates_total; i++)
    {
        double tr = MathMax(high[i] - low[i], 
                   MathMax(MathAbs(high[i] - close_arr[i + 1]), 
                          MathAbs(low[i] - close_arr[i + 1])));
        atr += tr;
        count++;
    }
    
    if (count == 0) return 0;
    return atr / count;
}

// ============ ADX Calculation ============
double CalculateADX(int shift, int rates_total)
{
    if (handle_ADX == INVALID_HANDLE)
        return 0;
    
    double adx_buffer[];
    ArraySetAsSeries(adx_buffer, true);
    
    int copied = CopyBuffer(handle_ADX, 0, shift, 1, adx_buffer);
    if (copied <= 0)
        return 0;
    
    return adx_buffer[0];
}

// ============ Stochastic Signal ============
STOCH_SIGNAL GetStochasticSignal(int shift, int rates_total)
{
    if (handle_Stoch == INVALID_HANDLE)
        return STOCH_NEUTRAL;
    
    double stoch_k[], stoch_d[];
    ArraySetAsSeries(stoch_k, true);
    ArraySetAsSeries(stoch_d, true);
    
    int copied_k = CopyBuffer(handle_Stoch, 0, shift, 2, stoch_k);
    int copied_d = CopyBuffer(handle_Stoch, 1, shift, 2, stoch_d);
    
    if (copied_k <= 0 || copied_d <= 0)
        return STOCH_NEUTRAL;
    
    double k_current = stoch_k[0];
    double d_current = stoch_d[0];
    double k_prev = stoch_k[1];
    double d_prev = stoch_d[1];
    
    // BUY: K cắt lên D và K < 20
    if (k_prev < d_prev && k_current > d_current && k_current < 20)
        return STOCH_BUY;
    
    // SELL: K cắt xuống D và K > 80
    if (k_prev > d_prev && k_current < d_current && k_current > 80)
        return STOCH_SELL;
    
    return STOCH_NEUTRAL;
}

// ============ Candle Type ============
CANDLE_TYPE GetCandleType(const double &open_arr[], const double &close_arr[], int shift)
{
    if (close_arr[shift] > open_arr[shift])
        return BULLISH;
    else if (close_arr[shift] < open_arr[shift])
        return BEARISH;
    else
        return NEUTRAL;
}

// ============ Swing Point Structure ============
struct SwingPoint
{
    double price;
    int bar;
};

// ============ Swing High ============
SwingPoint GetLastSwingHigh(const double &high[], int lookback, int shift, int rates_total)
{
    SwingPoint swing;
    swing.price = 0;
    swing.bar = 0;
    
    int end_i = MathMin(shift + lookback, rates_total - 1);
    
    for (int i = shift + 2; i < end_i - 1; i++)
    {
        if (high[i] > high[i - 1] && high[i] > high[i + 1] && high[i] > swing.price)
        {
            swing.price = high[i];
            swing.bar = i;
        }
    }
    
    return swing;
}

// ============ Swing Low ============
SwingPoint GetLastSwingLow(const double &low[], int lookback, int shift, int rates_total)
{
    SwingPoint swing;
    swing.price = 0;
    swing.bar = 0;
    
    int end_i = MathMin(shift + lookback, rates_total - 1);
    
    for (int i = shift + 2; i < end_i - 1; i++)
    {
        if (low[i] < low[i - 1] && low[i] < low[i + 1] && (swing.price == 0 || low[i] < swing.price))
        {
            swing.price = low[i];
            swing.bar = i;
        }
    }
    
    return swing;
}

// ============ Trend Detection ============
TREND_DIRECTION GetTrend(double ema50, double ema200, double price)
{
    double difference = MathAbs(ema50 - ema200);
    double threshold = price * Sideway_Threshold;
    
    if (difference < threshold)
        return SIDEWAY;
    
    if (ema50 > ema200)
        return UPTREND;
    else
        return DOWNTREND;
}

// ============ Volume Filter ============
bool IsVolumeStrong(const long &vol_arr[], int shift, int rates_total)
{
    long vol_current = vol_arr[shift];
    
    if (vol_current == 0)
        return false;
    
    int count = MathMin(20, rates_total - shift - 1);
    if (count <= 0)
        return false;
    
    double vol_ma = 0;
    for (int i = shift; i < shift + count && i < rates_total; i++)
        vol_ma += vol_arr[i];
    
    vol_ma /= count;
    
    return vol_current > vol_ma;
}

// ============ ATR Strong ============
bool IsATRStrong(const double &high[], const double &low[], const double &close_arr[], 
                 int shift, int rates_total)
{
    double atr = CalculateATR(high, low, close_arr, 14, shift, rates_total);
    double close_price = close_arr[shift];
    
    if (close_price <= 0)
        return false;
    
    double atr_percent = atr / close_price;
    return atr_percent > ATR_MinPercent;
}

// ============ Pullback Detection ============
bool IsPullback(SwingPoint swing, bool is_uptrend, const double &close_arr[], int shift, int lookback, int rates_total)
{
    for (int i = shift; i < shift + lookback && i < rates_total; i++)
    {
        if (is_uptrend && close_arr[i] < swing.price)
            return true;
        else if (!is_uptrend && close_arr[i] > swing.price)
            return true;
    }
    
    return false;
}

// ============ Generate Signal ============
TRADING_SIGNAL GenerateSignal(int shift, int rates_total, TREND_DIRECTION trend,
                               const double &close_arr[], const double &high[], 
                               const double &low[], const double &open_arr[], const long &vol_arr[])
{
    // 1. Check Trend
    if (trend == SIDEWAY)
        return SIGNAL_NEUTRAL;
    
    // 2. Check ADX
    double adx = CalculateADX(shift, rates_total);
    if (adx < ADX_Weak)
        return SIGNAL_NEUTRAL;
    
    // 3. Check ATR
    if (!IsATRStrong(high, low, close_arr, shift, rates_total))
        return SIGNAL_NEUTRAL;
    
    // 4. Check Stochastic
    STOCH_SIGNAL stoch = GetStochasticSignal(shift, rates_total);
    if (stoch == STOCH_NEUTRAL)
        return SIGNAL_NEUTRAL;
    
    // 5. Check Volume
    if (!IsVolumeStrong(vol_arr, shift, rates_total))
        return SIGNAL_NEUTRAL;
    
    // 6. Check Candle Confirmation
    CANDLE_TYPE candle = GetCandleType(open_arr, close_arr, shift);
    
    if (stoch == STOCH_BUY && candle == BULLISH)
    {
        SwingPoint swing = GetLastSwingHigh(high, 50, shift, rates_total);
        
        if (swing.price > 0 && close_arr[shift] > swing.price)
        {
            if (IsPullback(swing, true, close_arr, shift, 5, rates_total))
                return SIGNAL_BUY;
        }
    }
    else if (stoch == STOCH_SELL && candle == BEARISH)
    {
        SwingPoint swing = GetLastSwingLow(low, 50, shift, rates_total);
        
        if (swing.price > 0 && close_arr[shift] < swing.price)
        {
            if (IsPullback(swing, false, close_arr, shift, 5, rates_total))
                return SIGNAL_SELL;
        }
    }
    
    return SIGNAL_NEUTRAL;
}

// ============ Draw Label Helper ============
void DrawLabel(string name, string text, int x, int y, int font_size, color label_color)
{
    if (ObjectFind(0, name) >= 0)
        ObjectDelete(0, name);
    
    ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
    ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
    ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
    ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
    ObjectSetString(0, name, OBJPROP_TEXT, text);
    ObjectSetInteger(0, name, OBJPROP_FONTSIZE, font_size);
    ObjectSetString(0, name, OBJPROP_FONT, "Courier New");
    ObjectSetInteger(0, name, OBJPROP_COLOR, label_color);
}

// ============ Dashboard Drawing ============
void DrawDashboard(int rates_total, const double &close_arr[], const double &high[], 
                   const double &low[], const double &open_arr[], const long &vol_arr[])
{
    int y_pos = 20;
    int x_pos = 20;
    
    ObjectsDeleteAll(0, "DASH_");
    
    int shift = 0;
    
    // Title
    DrawLabel("DASH_TITLE", "===OTT INDICATOR===", x_pos, y_pos, 12, clrWhite);
    y_pos += 25;
    
    // Trend
    double ema50 = EMA50_Buffer[shift];
    double ema200 = EMA200_Buffer[shift];
    TREND_DIRECTION trend = GetTrend(ema50, ema200, close_arr[shift]);
    string trend_name = (trend == UPTREND) ? "UP" : (trend == DOWNTREND) ? "DOWN" : "SIDEWAY";
    color trend_color = (trend == UPTREND) ? clrBlue : (trend == DOWNTREND) ? clrRed : clrGray;
    
    DrawLabel("DASH_TREND", "Trend: " + trend_name, x_pos, y_pos, 11, trend_color);
    y_pos += 20;
    
    // ADX
    double adx = CalculateADX(shift, rates_total);
    string adx_strength = (adx > 25) ? "Strong" : (adx > 20) ? "Medium" : "Weak";
    color adx_color = (adx > 25) ? clrLime : (adx > 20) ? clrYellow : clrOrange;
    
    DrawLabel("DASH_ADX", "ADX: " + DoubleToString(adx, 1) + " (" + adx_strength + ")", 
              x_pos, y_pos, 11, adx_color);
    y_pos += 20;
    
    // ATR
    double atr = CalculateATR(high, low, close_arr, 14, shift, rates_total);
    bool atr_strong = IsATRStrong(high, low, close_arr, shift, rates_total);
    string atr_status = atr_strong ? "High" : "Low";
    color atr_color = atr_strong ? clrLime : clrOrange;
    
    DrawLabel("DASH_ATR", "ATR: " + DoubleToString(atr, 5) + " (" + atr_status + ")", 
              x_pos, y_pos, 11, atr_color);
    y_pos += 20;
    
    // Volume
    bool vol_strong = IsVolumeStrong(vol_arr, shift, rates_total);
    string vol_status = vol_strong ? "High" : "Low";
    color vol_color = vol_strong ? clrLime : clrOrange;
    
    DrawLabel("DASH_VOLUME", "Volume: " + vol_status, x_pos, y_pos, 11, vol_color);
    y_pos += 20;
    
    // Stochastic
    STOCH_SIGNAL stoch = GetStochasticSignal(shift, rates_total);
    string stoch_name = (stoch == STOCH_BUY) ? "BUY" : (stoch == STOCH_SELL) ? "SELL" : "NEUTRAL";
    color stoch_color = (stoch == STOCH_BUY) ? clrGreen : (stoch == STOCH_SELL) ? clrRed : clrGray;
    
    DrawLabel("DASH_STOCH", "Stochastic: " + stoch_name, x_pos, y_pos, 11, stoch_color);
    y_pos += 20;
    
    // Signal
    TRADING_SIGNAL signal = GenerateSignal(shift, rates_total, trend, close_arr, high, low, open_arr, vol_arr);
    string signal_name = (signal == SIGNAL_BUY) ? "BUY" : (signal == SIGNAL_SELL) ? "SELL" : "NEUTRAL";
    color signal_color = (signal == SIGNAL_BUY) ? clrGreen : (signal == SIGNAL_SELL) ? clrRed : clrGray;
    
    DrawLabel("DASH_SIGNAL", "Signal: " + signal_name, x_pos, y_pos, 12, signal_color);
    y_pos += 20;
    
    // Footer
    DrawLabel("DASH_FOOTER", "==================", x_pos, y_pos, 10, clrGray);
}

// ============ OnDeinit ============
void OnDeinit(const int reason)
{
    ObjectsDeleteAll(0, "DASH_");
    
    if (handle_ADX != INVALID_HANDLE)
        IndicatorRelease(handle_ADX);
    
    if (handle_Stoch != INVALID_HANDLE)
        IndicatorRelease(handle_Stoch);
}
