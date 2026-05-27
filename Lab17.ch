using System;
using System.Collections.Generic;
using System.Drawing;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace Laboratorka17
{
    public partial class Form1 : Form
    {
        TextBox txtChat = new TextBox();
        TextBox txtMessage = new TextBox();
        TextBox txtName = new TextBox();
        Button btnStartServer = new Button();
        Button btnConnect = new Button();
        Button btnSend = new Button();

        TcpListener server;
        List<TcpClient> clients = new List<TcpClient>();

        TcpClient client;
        NetworkStream clientStream;

        Thread serverThread;
        Thread receiveThread;

        bool serverStarted = false;
        bool clientConnected = false;

        public Form1()
        {
            CreateInterface();
        }

        private void CreateInterface()
        {
            Text = "Laboratorka 17";
            Width = 900;
            Height = 650;
            StartPosition = FormStartPosition.CenterScreen;
            Font = new Font("Segoe UI", 10);

            txtChat.Location = new Point(10, 10);
            txtChat.Size = new Size(860, 450);
            txtChat.Multiline = true;
            txtChat.ScrollBars = ScrollBars.Vertical;
            txtChat.ReadOnly = true;

            txtName.Location = new Point(10, 480);
            txtName.Size = new Size(180, 35);
            txtName.Text = "User";

            txtMessage.Location = new Point(200, 480);
            txtMessage.Size = new Size(500, 35);

            btnSend.Text = "Send";
            btnSend.Location = new Point(720, 480);
            btnSend.Size = new Size(150, 40);
            btnSend.Click += BtnSend_Click;

            btnStartServer.Text = "Start Server";
            btnStartServer.Location = new Point(10, 540);
            btnStartServer.Size = new Size(180, 45);
            btnStartServer.Click += BtnStartServer_Click;

            btnConnect.Text = "Connect Client";
            btnConnect.Location = new Point(210, 540);
            btnConnect.Size = new Size(180, 45);
            btnConnect.Click += BtnConnect_Click;

            Controls.Add(txtChat);
            Controls.Add(txtName);
            Controls.Add(txtMessage);
            Controls.Add(btnSend);
            Controls.Add(btnStartServer);
            Controls.Add(btnConnect);
        }

        private void BtnStartServer_Click(object sender, EventArgs e)
        {
            if (serverStarted)
                return;

            serverStarted = true;

            serverThread = new Thread(StartServer);
            serverThread.IsBackground = true;
            serverThread.Start();

            AddText("Server started on port 8888");
        }

        private void StartServer()
        {
            try
            {
                server = new TcpListener(IPAddress.Any, 8888);
                server.Start();

                while (true)
                {
                    TcpClient newClient = server.AcceptTcpClient();

                    lock (clients)
                    {
                        clients.Add(newClient);
                    }

                    Thread thread = new Thread(() => ProcessClient(newClient));
                    thread.IsBackground = true;
                    thread.Start();
                }
            }
            catch
            {
            }
        }

        private void ProcessClient(TcpClient tcpClient)
        {
            NetworkStream stream = tcpClient.GetStream();
            string userName = ReadMessage(stream);

            Broadcast(userName + " вошел в чат", tcpClient);
            AddText(userName + " вошел в чат");

            try
            {
                while (true)
                {
                    string message = ReadMessage(stream);

                    if (message == "")
                        break;

                    string fullMessage = userName + ": " + message;

                    AddText(fullMessage);
                    Broadcast(fullMessage, tcpClient);
                }
            }
            catch
            {
                AddText(userName + " покинул чат");
                Broadcast(userName + " покинул чат", tcpClient);
            }

            lock (clients)
            {
                clients.Remove(tcpClient);
            }

            tcpClient.Close();
        }

        private string ReadMessage(NetworkStream stream)
        {
            byte[] data = new byte[64];
            StringBuilder builder = new StringBuilder();

            int bytes;

            do
            {
                bytes = stream.Read(data, 0, data.Length);

                if (bytes == 0)
                    break;

                builder.Append(Encoding.Unicode.GetString(data, 0, bytes));
            }
            while (stream.DataAvailable);

            return builder.ToString();
        }

        private void Broadcast(string message, TcpClient senderClient)
        {
            byte[] data = Encoding.Unicode.GetBytes(message);

            lock (clients)
            {
                foreach (TcpClient c in clients)
                {
                    if (c == senderClient)
                        continue;

                    try
                    {
                        c.GetStream().Write(data, 0, data.Length);
                    }
                    catch
                    {
                    }
                }
            }
        }

        private void BtnConnect_Click(object sender, EventArgs e)
        {
            if (clientConnected)
                return;

            try
            {
                client = new TcpClient();
                client.Connect("127.0.0.1", 8888);

                clientStream = client.GetStream();

                byte[] data = Encoding.Unicode.GetBytes(txtName.Text);
                clientStream.Write(data, 0, data.Length);

                receiveThread = new Thread(ReceiveMessages);
                receiveThread.IsBackground = true;
                receiveThread.Start();

                clientConnected = true;

                AddText("Client connected");
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message);
            }
        }

        private void ReceiveMessages()
        {
            try
            {
                while (true)
                {
                    string message = ReadMessage(clientStream);

                    if (message != "")
                        AddText(message);
                }
            }
            catch
            {
                AddText("Connection closed");
            }
        }

        private void BtnSend_Click(object sender, EventArgs e)
        {
            if (!clientConnected)
                return;

            if (txtMessage.Text.Trim() == "")
                return;

            try
            {
                byte[] data = Encoding.Unicode.GetBytes(txtMessage.Text);
                clientStream.Write(data, 0, data.Length);

                AddText(txtName.Text + ": " + txtMessage.Text);
                txtMessage.Clear();
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message);
            }
        }

        private void AddText(string text)
        {
            if (txtChat.InvokeRequired)
            {
                txtChat.Invoke(new Action(() => AddText(text)));
                return;
            }

            txtChat.AppendText(text + Environment.NewLine);
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            try
            {
                clientStream?.Close();
                client?.Close();
                server?.Stop();
            }
            catch
            {
            }

            base.OnFormClosing(e);
        }
    }
}
