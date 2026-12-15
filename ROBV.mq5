//+------------------------------------------------------------------+
//|                                     ROBV.mq5                      |
//|        Força de Volume Comprador x Vendedor (janela / sessão)    |
//+------------------------------------------------------------------+
#property copyright "Atilos"
#property version   "1.00"
#property description "Força compradora = SomaVc/(SomaVc+SomaVv). Força vendedora = SomaVv/(SomaVc+SomaVv)."
#property description "Exibição em proporção (0-100%) ou centrada (-100 a +100)."

#property indicator_separate_window
#property indicator_buffers 8
#property indicator_plots   3

//--- Plot 0: força compradora (linha)
#property indicator_label1  "Força compradora (%)"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrLime
#property indicator_style1  STYLE_SOLID
#property indicator_width1  2

//--- Plot 1: força vendedora (linha)
#property indicator_label2  "Força vendedora (%)"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrRed
#property indicator_style2  STYLE_SOLID
#property indicator_width2  2

//--- Plot 2: força centrada (histograma colorido)
#property indicator_label3  "Força centrada"
#property indicator_type3   DRAW_COLOR_HISTOGRAM
#property indicator_color3  clrLime, clrRed
#property indicator_style3  STYLE_SOLID
#property indicator_width3  3

//+------------------------------------------------------------------+
//| Enumerações                                                      |
//+------------------------------------------------------------------+
enum ENUM_MODO_ACUM
  {
   ACUM_JANELA = 0,   // Janela de N barras
   ACUM_SESSAO = 1    // Acumulado da sessão
  };

enum ENUM_METODO_CLASS
  {
   CLASS_CLOSE_CLOSE = 0,  // Close vs Close anterior
   CLASS_CLOSE_OPEN  = 1   // Close vs Open
  };

enum ENUM_MODO_EXIB
  {
   EXIB_PROPORCAO = 0,  // Proporção (0-100%)
   EXIB_CENTRADA  = 1   // Centrada (-100 a +100)
  };

enum ENUM_FONTE_VOL
  {
   VOL_TICK = 0,  // Volume de ticks
   VOL_REAL = 1   // Volume real (se disponível)
  };

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "Cálculo"
input ENUM_MODO_ACUM      InpModoAcum    = ACUM_JANELA;       // Modo de acúmulo
input int                 InpJanela      = 20;                // Janela (N barras) - modo janela
input ENUM_METODO_CLASS   InpMetodo      = CLASS_CLOSE_CLOSE; // Classificação do volume
input ENUM_FONTE_VOL      InpFonteVol    = VOL_TICK;          // Fonte do volume
input bool                InpDividirEmp  = false;             // Dividir volume 50/50 em empate

input group "Visual"
input ENUM_MODO_EXIB      InpModoExib    = EXIB_PROPORCAO;    // Exibição
input double              InpNivelAlerta = 60.0;              // Nível de dominância (%) [50-100]
input color               InpCorCompra   = clrLime;           // Cor compradora
input color               InpCorVenda    = clrRed;            // Cor vendedora
input color               InpCorNivel    = clrDimGray;        // Cor dos níveis

input group "Alertas"
input bool                InpAlertas     = false;             // Ativar alertas
input bool                InpAlertaPopup = true;              // Alerta em popup
input bool                InpAlertaPush  = false;             // Alerta push (celular)

//+------------------------------------------------------------------+
//| Buffers                                                          |
//+------------------------------------------------------------------+
double BufCompra[];      // 0 - plot: força compradora
double BufVenda[];       // 1 - plot: força vendedora
double BufCentrada[];    // 2 - plot: histograma
double BufCentradaCor[]; // 3 - cor do histograma
double CumGlobC[];       // 4 - acumulado global de volume comprador (cálculo)
double CumGlobV[];       // 5 - acumulado global de volume vendedor (cálculo)
double CumSessC[];       // 6 - acumulado da sessão, compra (cálculo)
double CumSessV[];       // 7 - acumulado da sessão, venda (cálculo)

int      g_janela;
double   g_nivel;
datetime g_ultimoAlertaBarra = 0;

//+------------------------------------------------------------------+
//| Soma de compra/venda da barra i conforme o modo                  |
//+------------------------------------------------------------------+
void ObterSomas(const int i, double &somaC, double &somaV)
  {
   if(InpModoAcum == ACUM_SESSAO)
     {
      somaC = CumSessC[i];
      somaV = CumSessV[i];
     }
   else
     {
      int ant = i - g_janela;
      double baseC = (ant >= 0) ? CumGlobC[ant] : 0.0;
      double baseV = (ant >= 0) ? CumGlobV[ant] : 0.0;
      somaC = CumGlobC[i] - baseC;
      somaV = CumGlobV[i] - baseV;
     }
  }

//+------------------------------------------------------------------+
//| Inicialização                                                    |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_janela = (InpJanela < 1) ? 1 : InpJanela;
   g_nivel  = InpNivelAlerta;
   if(g_nivel < 50.0)  g_nivel = 50.0;
   if(g_nivel > 100.0) g_nivel = 100.0;

   SetIndexBuffer(0, BufCompra,       INDICATOR_DATA);
   SetIndexBuffer(1, BufVenda,        INDICATOR_DATA);
   SetIndexBuffer(2, BufCentrada,     INDICATOR_DATA);
   SetIndexBuffer(3, BufCentradaCor,  INDICATOR_COLOR_INDEX);
   SetIndexBuffer(4, CumGlobC,        INDICATOR_CALCULATIONS);
   SetIndexBuffer(5, CumGlobV,        INDICATOR_CALCULATIONS);
   SetIndexBuffer(6, CumSessC,        INDICATOR_CALCULATIONS);
   SetIndexBuffer(7, CumSessV,        INDICATOR_CALCULATIONS);

   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(2, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   // Cores definidas pelo usuário
   PlotIndexSetInteger(0, PLOT_LINE_COLOR, InpCorCompra);
   PlotIndexSetInteger(1, PLOT_LINE_COLOR, InpCorVenda);
   PlotIndexSetInteger(2, PLOT_COLOR_INDEXES, 2);
   PlotIndexSetInteger(2, PLOT_LINE_COLOR, 0, InpCorCompra);
   PlotIndexSetInteger(2, PLOT_LINE_COLOR, 1, InpCorVenda);

   // Níveis e escala conforme o modo de exibição
   if(InpModoExib == EXIB_PROPORCAO)
     {
      IndicatorSetDouble(INDICATOR_MINIMUM, 0.0);
      IndicatorSetDouble(INDICATOR_MAXIMUM, 100.0);
      IndicatorSetInteger(INDICATOR_LEVELS, 3);
      IndicatorSetDouble(INDICATOR_LEVELVALUE, 0, 50.0);
      IndicatorSetDouble(INDICATOR_LEVELVALUE, 1, g_nivel);
      IndicatorSetDouble(INDICATOR_LEVELVALUE, 2, 100.0 - g_nivel);
      PlotIndexSetInteger(0, PLOT_SHOW_DATA, true);
      PlotIndexSetInteger(1, PLOT_SHOW_DATA, true);
      PlotIndexSetInteger(2, PLOT_SHOW_DATA, false);
     }
   else
     {
      double nv = 2.0 * g_nivel - 100.0;
      IndicatorSetDouble(INDICATOR_MINIMUM, -100.0);
      IndicatorSetDouble(INDICATOR_MAXIMUM,  100.0);
      IndicatorSetInteger(INDICATOR_LEVELS, 3);
      IndicatorSetDouble(INDICATOR_LEVELVALUE, 0, 0.0);
      IndicatorSetDouble(INDICATOR_LEVELVALUE, 1, nv);
      IndicatorSetDouble(INDICATOR_LEVELVALUE, 2, -nv);
      PlotIndexSetInteger(0, PLOT_SHOW_DATA, false);
      PlotIndexSetInteger(1, PLOT_SHOW_DATA, false);
      PlotIndexSetInteger(2, PLOT_SHOW_DATA, true);
     }

   for(int k = 0; k < 3; k++)
     {
      IndicatorSetInteger(INDICATOR_LEVELCOLOR, k, InpCorNivel);
      IndicatorSetInteger(INDICATOR_LEVELSTYLE, k, STYLE_DOT);
     }

   IndicatorSetInteger(INDICATOR_DIGITS, 2);

   string nomeModo = (InpModoAcum == ACUM_JANELA) ? "Janela " + IntegerToString(g_janela) : "Sessão";
   IndicatorSetString(INDICATOR_SHORTNAME, "Força Vol C/V (" + nomeModo + ")");

   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Cálculo                                                          |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   if(rates_total < 2)
      return(0);

   int start = (prev_calculated > 0) ? prev_calculated - 1 : 0;

   for(int i = start; i < rates_total; i++)
     {
      //--- volume da barra
      double vol = (InpFonteVol == VOL_REAL) ? (double)volume[i] : (double)tick_volume[i];

      //--- referência de classificação
      double ref;
      if(InpMetodo == CLASS_CLOSE_CLOSE)
         ref = (i > 0) ? close[i - 1] : close[i];
      else
         ref = open[i];

      double vc = 0.0, vv = 0.0;
      if(close[i] > ref)
         vc = vol;
      else if(close[i] < ref)
         vv = vol;
      else if(InpDividirEmp)
        {
         vc = vol * 0.5;
         vv = vol * 0.5;
        }

      //--- acumulado global
      CumGlobC[i] = ((i > 0) ? CumGlobC[i - 1] : 0.0) + vc;
      CumGlobV[i] = ((i > 0) ? CumGlobV[i - 1] : 0.0) + vv;

      //--- acumulado da sessão (reinicia na virada do dia, hora do servidor)
      bool novaSessao = (i == 0) || ((time[i] / 86400) != (time[i - 1] / 86400));
      if(novaSessao)
        {
         CumSessC[i] = vc;
         CumSessV[i] = vv;
        }
      else
        {
         CumSessC[i] = CumSessC[i - 1] + vc;
         CumSessV[i] = CumSessV[i - 1] + vv;
        }

      //--- somas conforme modo
      double somaC, somaV;
      ObterSomas(i, somaC, somaV);
      double total = somaC + somaV;

      double fCompra   = (total > 0.0) ? somaC / total * 100.0 : 50.0;
      double fVenda    = (total > 0.0) ? somaV / total * 100.0 : 50.0;
      double fCentrada = (total > 0.0) ? (somaC - somaV) / total * 100.0 : 0.0;

      //--- preenche buffers conforme exibição
      if(InpModoExib == EXIB_PROPORCAO)
        {
         BufCompra[i]      = fCompra;
         BufVenda[i]       = fVenda;
         BufCentrada[i]    = EMPTY_VALUE;
         BufCentradaCor[i] = 0;
        }
      else
        {
         BufCompra[i]      = EMPTY_VALUE;
         BufVenda[i]       = EMPTY_VALUE;
         BufCentrada[i]    = fCentrada;
         BufCentradaCor[i] = (fCentrada >= 0.0) ? 0 : 1;
        }
     }

   //--- alertas (avaliados na última barra fechada, uma vez por barra)
   if(InpAlertas && prev_calculated > 0 && rates_total >= 4)
     {
      int b1 = rates_total - 2; // última barra fechada
      int b0 = rates_total - 3; // barra anterior a ela

      if(time[b1] != g_ultimoAlertaBarra)
        {
         double c1, v1, c0, v0;
         ObterSomas(b1, c1, v1);
         ObterSomas(b0, c0, v0);

         double t1 = c1 + v1, t0 = c0 + v0;
         double fc1 = (t1 > 0.0) ? c1 / t1 * 100.0 : 50.0;
         double fc0 = (t0 > 0.0) ? c0 / t0 * 100.0 : 50.0;
         double fv1 = 100.0 - fc1;
         double fv0 = 100.0 - fc0;

         string msg = "";
         if(fc0 < g_nivel && fc1 >= g_nivel)
            msg = "Dominância compradora: força compradora acima de " + DoubleToString(g_nivel, 1) + "%";
         else if(fv0 < g_nivel && fv1 >= g_nivel)
            msg = "Dominância vendedora: força vendedora acima de " + DoubleToString(g_nivel, 1) + "%";
         else if(fc0 <= 50.0 && fc1 > 50.0)
            msg = "Virada para comprador: força compradora cruzou 50% para cima";
         else if(fc0 >= 50.0 && fc1 < 50.0)
            msg = "Virada para vendedor: força compradora cruzou 50% para baixo";

         if(msg != "")
           {
            string full = _Symbol + " " + EnumToString(_Period) + " - " + msg;
            if(InpAlertaPopup) Alert(full);
            if(InpAlertaPush)  SendNotification(full);
            g_ultimoAlertaBarra = time[b1];
           }
        }
     }

   return(rates_total);
  }
//+------------------------------------------------------------------+
